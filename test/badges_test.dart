import 'package:flutter_test/flutter_test.dart';
import 'package:hesabi/services/badges.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a badge unlocks only once', () async {
    expect(await BadgeService.unlock(BadgeId.firstBackup), isTrue);
    expect(await BadgeService.unlock(BadgeId.firstBackup), isFalse);
    expect(await BadgeService.unlocked(), {BadgeId.firstBackup});
  });

  test('every badge has a name and a description', () {
    expect(kBadges.length, BadgeId.values.length);
    for (final id in BadgeId.values) {
      final b = badgeDef(id);
      expect(b.name, isNotEmpty);
      expect(b.description, isNotEmpty);
    }
  });
}
