import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'database.dart';

/// Achievement badges. Names and rules are placeholders to confirm with the owner.
enum BadgeId { firstCustomer, firstPayment, settledCustomer, hundredEntries, firstBackup }

class BadgeDef {
  final BadgeId id;
  final String name;
  final String description;

  const BadgeDef({required this.id, required this.name, required this.description});
}

const kBadges = <BadgeDef>[
  BadgeDef(id: BadgeId.firstCustomer, name: 'أول عميل', description: 'أضفت أول عميل إلى حسابي'),
  BadgeDef(id: BadgeId.firstPayment, name: 'أول دفعة', description: 'سجّلت أول دفعة من عميل'),
  BadgeDef(id: BadgeId.settledCustomer, name: 'تسوية كاملة', description: 'وصل رصيد أحد العملاء إلى الصفر'),
  BadgeDef(id: BadgeId.hundredEntries, name: '100 عملية', description: 'سجّلت 100 عملية في الدفتر'),
  BadgeDef(id: BadgeId.firstBackup, name: 'أول نسخة احتياطية', description: 'حفظت أول نسخة احتياطية لبياناتك'),
];

BadgeDef badgeDef(BadgeId id) => kBadges.firstWhere((b) => b.id == id);

/// The app action that may have just earned badges.
enum BadgeTrigger { customerAdded, entrySaved, backupExported }

class BadgeService {
  BadgeService._();

  static const _key = 'unlocked_badges';

  /// Marks [id] as unlocked on this device. Returns true only the first time.
  static Future<bool> unlock(BadgeId id) async {
    final prefs = await SharedPreferences.getInstance();
    final done = prefs.getStringList(_key) ?? const <String>[];
    if (done.contains(id.name)) return false;
    await prefs.setStringList(_key, [...done, id.name]);
    return true;
  }

  static Future<Set<BadgeId>> unlocked() async {
    final prefs = await SharedPreferences.getInstance();
    final names = prefs.getStringList(_key) ?? const <String>[];
    return {for (final id in BadgeId.values) if (names.contains(id.name)) id};
  }

  /// Badges that [trigger] has just earned, unlocked now, in display order.
  static Future<List<BadgeDef>> earned(BadgeTrigger trigger, {int? customerId}) async {
    final fresh = <BadgeDef>[];
    for (final id in await _candidates(trigger, customerId)) {
      if (await unlock(id)) fresh.add(badgeDef(id));
    }
    return fresh;
  }

  static Future<List<BadgeId>> _candidates(BadgeTrigger trigger, int? customerId) async {
    final db = AppDatabase.instance;
    switch (trigger) {
      case BadgeTrigger.customerAdded:
        final customers = await db.customerSummaries();
        return customers.isEmpty ? const [] : const [BadgeId.firstCustomer];
      case BadgeTrigger.backupExported:
        return const [BadgeId.firstBackup];
      case BadgeTrigger.entrySaved:
        final out = <BadgeId>[];
        if (await db.countEntries(type: EntryType.payment) > 0) {
          out.add(BadgeId.firstPayment);
        }
        if (customerId != null) {
          final list = await db.customerSummaries(customerId: customerId);
          if (list.isNotEmpty) {
            final s = list.first;
            if (s.totalDebt > 0 && s.balance.abs() < 0.005) {
              out.add(BadgeId.settledCustomer);
            }
          }
        }
        if (await db.countEntries() >= 100) {
          out.add(BadgeId.hundredEntries);
        }
        return out;
    }
  }
}
