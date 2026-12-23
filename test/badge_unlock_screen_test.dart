import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hesabi/screens/badge_unlock_screen.dart';
import 'package:hesabi/services/badges.dart';
import 'package:hesabi/widgets/gold_particles.dart';

Widget _host({required bool reduced}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: BadgeUnlockScreen(badge: kBadges.first),
      ),
    );

void main() {
  testWidgets('reduced motion shows the badge static, with no particles', (tester) async {
    await tester.pumpWidget(_host(reduced: true));
    await tester.pumpAndSettle();

    expect(find.text('تم فتح شارة جديدة'), findsOneWidget);
    expect(find.text(kBadges.first.name), findsOneWidget);
    expect(find.byType(GoldParticles), findsNothing);
  });

  testWidgets('particles burst once the badge lands, then the screen goes quiet', (tester) async {
    await tester.pumpWidget(_host(reduced: false));

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(GoldParticles), findsNothing); // still rising

    await tester.pump(const Duration(milliseconds: 500)); // past the 0.45 s landing
    await tester.pump(const Duration(milliseconds: 16)); // origin measured, burst built
    expect(find.byType(GoldParticles), findsOneWidget);

    // Settling only succeeds once the ticker has stopped after the burst.
    await tester.pumpAndSettle();
  });
}
