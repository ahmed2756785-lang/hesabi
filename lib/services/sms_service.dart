import 'dart:io';

import 'package:permission_handler/permission_handler.dart';
import 'package:telephony/telephony.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/format.dart';
import 'voice_parser.dart';

class SmsService {
  SmsService._();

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

    buffer.write('شكراً لتعاملكم معنا - $shopName');
    return buffer.toString();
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

    return 'السلام عليكم $customerName،\n'
        'كشف حسابكم لدى $shopName:\n'
        'إجمالي الديون: ${formatMoney(totalDebt)}\n'
        'إجمالي المدفوع: ${formatMoney(totalPaid)}\n'
        '$remainingLine';
  }

  static String cleanPhone(String phone) =>
      VoiceParser.normalize(phone).replaceAll(RegExp(r'[^\d+]'), '');

  /// On Android, sends silently when SMS permission is granted.
  /// Otherwise opens the phone's messaging app with the text pre-filled.
  /// Returns true only when the message was sent without user interaction.
  static Future<bool> send({
    required String phone,
    required String message,
  }) async {
    final number = cleanPhone(phone);
    if (number.isEmpty) return false;

    if (Platform.isAndroid && (await Permission.sms.request()).isGranted) {
      try {
        await Telephony.instance.sendSms(to: number, message: message);
        return true;
      } catch (_) {
        // Fall back to the messaging app below.
      }
    }

    await openComposer(number, message);
    return false;
  }

  static Future<void> openComposer(String number, String message) async {
    final uri = Uri.parse('sms:$number?body=${Uri.encodeComponent(message)}');
    await launchUrl(uri);
  }
}
