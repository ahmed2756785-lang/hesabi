import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'app_settings.dart';
import 'database.dart';

/// Full backup of the ledger as one JSON file. Each customer is a separate
/// section that holds all of their debts and payments.
class BackupService {
  BackupService._();

  static const _format = 'hesabi-backup';
  static const _version = 1;

  /// Writes the backup file and opens the share sheet (Files, WhatsApp, Drive...).
  static Future<void> share() async {
    final now = DateTime.now();
    final data = {
      'format': _format,
      'version': _version,
      'exportedAt': now.toIso8601String(),
      'shopName': await AppSettings.shopName(),
      'customers': await AppDatabase.instance.backupCustomers(),
    };

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/hesabi-backup-${_stamp(now)}.json');
    await file.writeAsString(
      JsonEncoder.withIndent('  ').convert(data),
      flush: true,
    );

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'نسخة احتياطية - حسابي',
    );
  }

  /// Lets the owner pick a backup file and replaces all data with it.
  /// Returns the number of customers restored, or null if the pick was cancelled.
  static Future<int?> pickAndRestore() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    final path = picked?.files.single.path;
    if (path == null) return null;

    final decoded = jsonDecode(await File(path).readAsString());
    if (decoded is! Map ||
        decoded['format'] != _format ||
        decoded['customers'] is! List) {
      throw const FormatException('هذا الملف ليس نسخة احتياطية صالحة من حسابي');
    }

    final customers =
        (decoded['customers'] as List).cast<Map<String, Object?>>();
    await AppDatabase.instance.restoreCustomers(customers);
    return customers.length;
  }

  static String _stamp(DateTime d) =>
      '${d.year}${_two(d.month)}${_two(d.day)}-${_two(d.hour)}${_two(d.minute)}';

  static String _two(int n) => n.toString().padLeft(2, '0');
}
