import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hesabi/widgets/tilt_badge.dart';

void main() {
  test('from rest, a step moves monotonically and never overshoots', () {
    final s = CriticalSpring()..target = 1.0;
    var prev = s.position;
    for (var i = 0; i < 360; i++) {
      s.step(1 / 60);
      expect(s.position, greaterThanOrEqualTo(prev - 1e-12));
      expect(s.position, lessThanOrEqualTo(1.0 + 1e-12));
      prev = s.position;
    }
    expect(s.position, closeTo(1.0, 1e-3));
  });

  test('never crosses its target, for any start, velocity and frame time', () {
    final rnd = math.Random(42);
    for (var trial = 0; trial < 200; trial++) {
      final s = CriticalSpring()
        ..position = (rnd.nextDouble() * 2 - 1) * 0.2
        ..velocity = (rnd.nextDouble() * 2 - 1) * 20
        ..target = (rnd.nextDouble() * 2 - 1) * 0.2;
      final side = (s.position - s.target).sign;
      for (var i = 0; i < 300; i++) {
        s.step(1 / 240 + rnd.nextDouble() * (1 / 20));
        expect((s.position - s.target) * side, greaterThanOrEqualTo(-1e-12));
      }
    }
  });

  test('a zero or negative frame time changes nothing', () {
    final s = CriticalSpring()
      ..position = 0.1
      ..velocity = 0.5
      ..target = 0;
    s.step(0);
    s.step(-1);
    expect(s.position, 0.1);
    expect(s.velocity, 0.5);
  });

  test('tilt is clamped to 12 degrees and the finger turns the near side toward the viewer', () {
    expect(TiltController.maxTilt, closeTo(12 * math.pi / 180, 1e-12));

    final t = TiltController()..aimAt(5, -5);
    expect(t.turnY.target, closeTo(TiltController.maxTilt, 1e-12));
    expect(t.turnX.target, closeTo(TiltController.maxTilt, 1e-12));

    for (var i = 0; i < 600; i++) {
      t.step(1 / 60);
      expect(t.turnX.position.abs(), lessThanOrEqualTo(TiltController.maxTilt + 1e-9));
      expect(t.turnY.position.abs(), lessThanOrEqualTo(TiltController.maxTilt + 1e-9));
    }

    // Finger on the right: the right side comes forward, so the Y turn is positive.
    final right = TiltController()..aimAt(1, 0);
    expect(right.turnY.target, greaterThan(0));

    // Finger low: the bottom side comes forward, so the X turn is negative.
    final low = TiltController()..aimAt(0, 1);
    expect(low.turnX.target, lessThan(0));

    t.release();
    expect(t.turnX.target, 0);
    expect(t.turnY.target, 0);
  });
}
