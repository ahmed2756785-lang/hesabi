import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// One burst of gold particles, drawn in a single CustomPainter. Each position
/// is a closed-form function of [clock], so the burst costs no work between frames.
class GoldParticles extends StatelessWidget {
  const GoldParticles({
    super.key,
    required this.clock,
    required this.origin,
    required this.startAt,
    this.count = 70,
    this.seed = 7,
  });

  /// Seconds since the screen opened.
  final ValueListenable<double> clock;

  /// Where the burst starts, in this widget's coordinates.
  final Offset origin;

  /// Clock time when the burst starts.
  final double startAt;

  final int count;
  final int seed;

  /// Seconds each particle lives.
  static const double life = 1.4;

  /// Pixels per second squared.
  static const double gravity = 1100;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _BurstPainter(
            clock: clock,
            origin: origin,
            startAt: startAt,
            particles: _generate(count, seed),
          ),
        ),
      ),
    );
  }
}

class _Particle {
  const _Particle(this.vx, this.vy, this.spin, this.size, this.color);

  final double vx;
  final double vy;
  final double spin;
  final double size;
  final Color color;
}

List<_Particle> _generate(int count, int seed) {
  final rnd = math.Random(seed);
  const palette = [
    Color(0xFFFFD76A),
    Color(0xFFF5B82E),
    Color(0xFFFFF1B8),
    Color(0xFFFFC93C), // the yellow check in the app logo
  ];
  return List.generate(count, (i) {
    // Upward fan, about 135 degrees wide.
    final angle = -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 1.5;
    final speed = 380 + rnd.nextDouble() * 520;
    return _Particle(
      math.cos(angle) * speed,
      math.sin(angle) * speed,
      (rnd.nextDouble() - 0.5) * 12,
      4 + rnd.nextDouble() * 4,
      palette[i % palette.length],
    );
  });
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.clock,
    required this.origin,
    required this.startAt,
    required this.particles,
  }) : super(repaint: clock);

  final ValueListenable<double> clock;
  final Offset origin;
  final double startAt;
  final List<_Particle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value - startAt;
    if (t < 0 || t > GoldParticles.life) return;

    final alpha = (255 * (1 - t / GoldParticles.life)).round();
    final paint = Paint();
    for (final p in particles) {
      final x = origin.dx + p.vx * t;
      final y = origin.dy + p.vy * t + 0.5 * GoldParticles.gravity * t * t;
      paint.color = p.color.withAlpha(alpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.45),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) =>
      old.origin != origin || old.startAt != startAt;
}
