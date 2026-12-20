import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/format.dart';
import 'app_settings.dart';
import 'database.dart';
import 'voice_parser.dart';

class SmsStatus {
  SmsStatus._();
  static const sending = 'sending';
  static const sent = 'sent';
  static const delivered = 'delivered';
  static const failed = 'failed';
  static const manual = 'manual';
}

class SmsOutcome {
  final String status;
  final String error;
  final bool permissionDenied;

  const SmsOutcome(
    this.status, {
    this.error = '',
    this.permissionDenied = false,
  });
}

class SmsService {
  SmsService._();

  static const _channel = MethodChannel('hesabi/sms');
  static const _countryCode = '967';
  static const _sendTimeout = Duration(seconds: 60);

  /// Call once at startup: receives delivery reports from the Android side.
  static void init() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'delivery') {
        final args = Map<String, Object?>.from(call.arguments as Map);
        final id = int.tryParse('${args['id']}');
        if (id != null) {
          await AppDatabase.instance.updateSmsStatus(id, SmsStatus.delivered);
        }
      }
      return null;
    });
  }

  /// Converts a locally written number to international form (Yemen by default).
  /// 0777123456 -> +967777123456, 00967... -> +967..., +... stays as is.
  static String normalizePhone(String raw) {
    final digits = VoiceParser.normalize(raw).replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('+')) return digits;
    if (digits.startsWith('00')) return '+${digits.substring(2)}';
    if (digits.startsWith('0')) return '+$_countryCode${digits.substring(1)}';
    if (digits.startsWith(_countryCode) && digits.length >= 12) return '+$digits';
    return '+$_countryCode$digits';
  }

  /// Sent after a payment: amount paid, total debt, and what remains.
  static String paymentMessage({
    required String shopName,
    required String customerName,
    required double paid,
    required double totalDebt,
    required double remaining,
  }) {
    final buffer = StringBuffer()
      ..writeln('السلام عليكم $customerName،')
      ..writeln('تم استلام دفعة بمبلغ ${formatMoney(paid)}.')
      ..writeln('إجمالي الدين: ${formatMoney(totalDebt)}');

    if (remaining > 0.005) {
      buffer.writeln('المتبقي: ${formatMoney(remaining)}');
    } else if (remaining < -0.005) {
      buffer.writeln('رصيد دائن لصالحكم: ${formatMoney(-remaining)}');
    } else {
      buffer.writeln('تم تسديد الدين بالكامل، شكراً لكم.');
    }

    buffer.write('شكراً لتعاملكم معنا${_signature(shopName)}');
    return buffer.toString();
  }

  /// The shop's name on its own line at the end of every message.
  static String _signature(String shopName) {
    final name = shopName.trim();
    return name.isEmpty ? '' : '\n$name';
  }

  /// Full account statement, sent on demand.
  static String balanceMessage({
    required String shopName,
    required String customerName,
    required double totalDebt,
    required double totalPaid,
    required double balance,
  }) {
    final String remainingLine;
    if (balance > 0.005) {
      remainingLine = 'المتبقي عليكم: ${formatMoney(balance)}';
    } else if (balance < -0.005) {
      remainingLine = 'رصيد دائن لصالحكم: ${formatMoney(-balance)}';
    } else {
      remainingLine = 'حسابكم خالٍ من الديون، شكراً لكم.';
    }

    final shop = shopName.trim();
    final header = shop.isEmpty ? 'كشف حسابكم:' : 'كشف حسابكم لدى $shop:';
    return 'السلام عليكم $customerName،\n'
        '$header\n'
        'إجمالي الديون: ${formatMoney(totalDebt)}\n'
        'إجمالي المدفوع: ${formatMoney(totalPaid)}\n'
        '$remainingLine${_signature(shopName)}';
  }

  /// Sends the text, records it in the message log, and returns the outcome.
  /// On Android the message is sent directly; elsewhere the messaging app opens.
  static Future<SmsOutcome> sendAndLog({
    required int customerId,
    required String phone,
    required String message,
  }) async {
    final db = AppDatabase.instance;
    final number = normalizePhone(phone);

    if (number.isEmpty) {
      const error = 'لا يوجد رقم هاتف للعميل';
      await db.addSmsLog(
        customerId: customerId,
        phone: phone,
        message: message,
        status: SmsStatus.failed,
        error: error,
      );
      return const SmsOutcome(SmsStatus.failed, error: error);
    }

    final mode = await AppSettings.smsMode();
    if (!Platform.isAndroid || mode == 'composer') {
      await openComposer(number, message);
      await db.addSmsLog(
        customerId: customerId,
        phone: number,
        message: message,
        status: SmsStatus.manual,
      );
      return const SmsOutcome(SmsStatus.manual);
    }

    final permission = await Permission.sms.request();
    if (!permission.isGranted) {
      const error = 'صلاحية إرسال الرسائل غير ممنوحة';
      await db.addSmsLog(
        customerId: customerId,
        phone: number,
        message: message,
        status: SmsStatus.failed,
        error: error,
      );
      return const SmsOutcome(
        SmsStatus.failed,
        error: error,
        permissionDenied: true,
      );
    }

    final logId = await db.addSmsLog(
      customerId: customerId,
      phone: number,
      message: message,
      status: SmsStatus.sending,
    );

    var status = SmsStatus.failed;
    var error = '';
    try {
      final reply = await _channel
          .invokeMethod<String>('send', {
            'phone': number,
            'message': message,
            'id': '$logId',
          })
          .timeout(_sendTimeout);
      if (reply == 'sent') {
        status = SmsStatus.sent;
      } else {
        error = 'تعذر إرسال الرسالة من الهاتف';
      }
    } on TimeoutException {
      error = 'انتهت مهلة الإرسال';
    } on MissingPluginException {
      await openComposer(number, message);
      status = SmsStatus.manual;
    } on PlatformException catch (e) {
      error = e.message ?? 'خطأ في الإرسال';
    }

    await db.updateSmsStatus(logId, status, error: error);
    return SmsOutcome(status, error: error);
  }

  static Future<void> openComposer(String number, String message) async {
    final uri = Uri.parse('sms:$number?body=${Uri.encodeComponent(message)}');
    await launchUrl(uri);
  }
}
