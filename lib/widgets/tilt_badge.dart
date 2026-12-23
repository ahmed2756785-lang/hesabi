import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Critically damped spring (damping ratio 1): it settles in the shortest time
/// and never overshoots. From rest it moves monotonically toward [target]. If it
/// is moving fast enough to cross the target, that crossing velocity is removed,
/// so it cannot bounce past the target.
class CriticalSpring {
  CriticalSpring({this.stiffness = 300}) : _omega = math.sqrt(stiffness);

  final double stiffness;
  final double _omega;

  double position = 0;
  double velocity = 0;
  double target = 0;

  bool get isAtRest =>
      (position - target).abs() < 1e-4 && velocity.abs() < 1e-3;

  /// Advances by [dt] seconds. The closed-form solution is exact for any [dt],
  /// so it stays stable at any frame rate.
  void step(double dt) {
    if (dt <= 0) return;
    final y0 = position - target;
    // y(t) = (y0 + b·t)·e^(-ω·t) with b = v0 + ω·y0
    var b = velocity + _omega * y0;
    if (b * y0 < 0) b = 0; // would cross the target: drop that velocity
    final decay = math.exp(-_omega * dt);
    final y = y0 + b * dt;
    position = target + y * decay;
    velocity = (b - _omega * y) * decay;
    if (isAtRest) {
      position = target;
      velocity = 0;
    }
  }
}

/// Tilt of the badge: two springs, one per axis, fed by the finger.
class TiltController extends ChangeNotifier {
  /// Largest tilt in either direction: 12 degrees.
  static const double maxTilt = 12 * math.pi / 180;

  final CriticalSpring turnX = CriticalSpring(); // forward and back
  final CriticalSpring turnY = CriticalSpring(); // left and right

  /// Aims at a point on the badge. [nx] and [ny] are normalized to -1..1 from
  /// its centre. The side under the finger comes toward the viewer.
  /// With this matrix convention (z grows away from the viewer), a positive
  /// turn about Y brings the right edge forward, and a negative turn about X
  /// brings the bottom edge forward.
  void aimAt(double nx, double ny) {
    turnY.target = _unit(nx) * maxTilt;
    turnX.target = -_unit(ny) * maxTilt;
    notifyListeners();
  }

  /// Springs back to rest.
  void release() {
    turnX.target = 0;
    turnY.target = 0;
    notifyListeners();
  }

  bool get isAtRest => turnX.isAtRest && turnY.isAtRest;

  void step(double dt) {
    if (isAtRest) return;
    turnX.step(dt);
    turnY.step(dt);
    notifyListeners();
  }
}

double _unit(double v) => v < -1 ? -1 : (v > 1 ? 1 : v);

/// A solid badge. Its face sits on a front layer, and darker layers behind it
/// show the thickness of the edge as it turns. The highlight and the floor
/// shadow respond to the tilt.
class TiltBadge extends StatelessWidget {
  const TiltBadge({
    super.key,
    required this.tilt,
    required this.size,
    required this.face,
    this.interactive = true,
    this.onInteract,
    this.thickness = 6,
  });

  final TiltController tilt;
  final double size;
  final Widget face;

  /// False shows the badge static, with no pointer handling.
  final bool interactive;

  /// Called on every pointer event, so the screen can keep its ticker running.
  final VoidCallback? onInteract;

  /// Number of darker layers behind the face.
  final int thickness;

  /// Perspective, then rotation about X and Y, then the offset along the normal.
  static Matrix4 _pose(double x, double y, double z) => Matrix4.identity()
    ..setEntry(3, 2, 0.001)
    ..rotateX(x)
    ..rotateY(y)
    ..translate(0.0, 0.0, z);

  @override
  Widget build(BuildContext context) {
    final badge = ListenableBuilder(
      listenable: tilt,
      builder: (context, _) {
        final x = tilt.turnX.position;
        final y = tilt.turnY.position;
        final tiltX = x / TiltController.maxTilt; // -1..1
        final tiltY = y / TiltController.maxTilt;

        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Floor shadow: it moves opposite to the tilt.
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0x66000000),
                    blurRadius: size * 0.14,
                    spreadRadius: size * 0.01,
                    offset: Offset(-tiltY * size * 0.06, size * 0.07 + tiltX * size * 0.02),
                  ),
                ],
              ),
              child: SizedBox(width: size * 0.82, height: size * 0.82),
            ),
            for (var i = thickness; i >= 1; i--)
              _layer(
                size: size,
                pose: _pose(x, y, i * 1.2),
                child: const _Rim(),
              ),
            _layer(
              size: size,
              pose: _pose(x, y, 0),
              child: ClipOval(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    face,
                    // Specular highlight: moves opposite to the tilt.
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(-tiltY * 0.6, -tiltX * 0.6),
                            radius: 0.8,
                            colors: const [Color(0x59FFFFFF), Color(0x00FFFFFF)],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );

    if (!interactive) {
      return SizedBox(width: size, height: size, child: badge);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (d) => _aim(d.localPosition),
      onPanUpdate: (d) => _aim(d.localPosition),
      onPanEnd: (_) => tilt.release(),
      onPanCancel: tilt.release,
      child: SizedBox(width: size, height: size, child: badge),
    );
  }

  void _aim(Offset p) {
    final half = size / 2;
    tilt.aimAt((p.dx - half) / half, (p.dy - half) / half);
    onInteract?.call();
  }

  Widget _layer({required double size, required Matrix4 pose, required Widget child}) {
    return Transform(
      alignment: Alignment.center,
      transform: pose,
      child: SizedBox(width: size, height: size, child: child),
    );
  }
}

/// The darker layer behind the face, which shows as the badge's edge.
class _Rim extends StatelessWidget {
  const _Rim();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB7791F), Color(0xFF6B4410)],
        ),
      ),
    );
  }
}
