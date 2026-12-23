import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../services/badges.dart';
import '../widgets/gold_particles.dart';
import '../widgets/tilt_badge.dart';

/// Full-screen celebration for one newly unlocked badge.
///
/// Layout values are provisional until the Figma frame is linked. Visual
/// constants live in this file so they can be replaced in one place.
class BadgeUnlockScreen extends StatefulWidget {
  const BadgeUnlockScreen({super.key, required this.badge});

  final BadgeDef badge;

  @override
  State<BadgeUnlockScreen> createState() => _BadgeUnlockScreenState();
}

class _BadgeUnlockScreenState extends State<BadgeUnlockScreen>
    with SingleTickerProviderStateMixin {
  // Timeline, in seconds from opening.
  static const double _fadeSeconds = 0.25;
  static const double _riseSeconds = 0.45; // the badge lands; the burst starts
  static const double _stopAfter = _riseSeconds + GoldParticles.life;

  static const double _badgeSize = 220;

  late final Ticker _ticker = createTicker(_onTick);
  final _clock = ValueNotifier<double>(0);
  final _tilt = TiltController();
  final _stackKey = GlobalKey();
  final _badgeKey = GlobalKey();

  bool _initialized = false;
  bool _reduced = false;
  bool _burstStarted = false;
  double _base = 0; // seconds already elapsed before the ticker last restarted
  double _last = 0; // last time handled by _onTick
  Offset? _origin;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      // Already landed and done: show the badge static, with no burst.
      _clock.value = _stopAfter + 1;
      _burstStarted = true;
    } else {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    if (_ticker.isActive) _ticker.stop();
    _ticker.dispose();
    _clock.dispose();
    _tilt.dispose();
    super.dispose();
  }

  /// The one ticker: it drives the rise and fade, the tilt springs and the burst.
  void _onTick(Duration elapsed) {
    final now = _base + elapsed.inMicroseconds / 1e6;
    final dt = now - _last;
    _last = now;
    _clock.value = now;
    _tilt.step(dt);

    if (!_burstStarted && now >= _riseSeconds) {
      _burstStarted = true;
      HapticFeedback.mediumImpact();
      // The badge is at rest now, so its position is correct to measure.
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureOrigin());
    }
    if (now >= _stopAfter && _tilt.isAtRest) _ticker.stop();
  }

  /// Restarts the ticker when the finger touches the badge after it stopped.
  void _wake() {
    if (_reduced || _ticker.isActive) return;
    _base = _last;
    _ticker.start();
  }

  void _measureOrigin() {
    if (!mounted) return;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final badge = _badgeKey.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null || badge == null || !badge.hasSize || !stack.hasSize) return;
    final center = badge.localToGlobal(badge.size.center(Offset.zero));
    setState(() => _origin = stack.globalToLocal(center));
  }

  @override
  Widget build(BuildContext context) {
    final origin = _origin;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          key: _stackKey,
          children: [
            ValueListenableBuilder<double>(
              valueListenable: _clock,
              builder: (context, t, child) => Opacity(
                opacity: _unit(t / _fadeSeconds),
                child: child,
              ),
              child: const _Scrim(),
            ),
            SafeArea(
              child: Column(
                children: [
                  const Spacer(),
                  ValueListenableBuilder<double>(
                    valueListenable: _clock,
                    builder: (context, t, child) {
                      final p = Curves.easeOutCubic.transform(_unit(t / _riseSeconds));
                      return Opacity(
                        opacity: _unit(t / _fadeSeconds),
                        child: Transform.translate(
                          offset: Offset(0, (1 - p) * 70),
                          child: Transform.scale(scale: 0.9 + 0.1 * p, child: child),
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: _badgeKey,
                      child: TiltBadge(
                        tilt: _tilt,
                        size: _badgeSize,
                        interactive: !_reduced,
                        onInteract: _wake,
                        face: const _BadgeFace(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  ValueListenableBuilder<double>(
                    valueListenable: _clock,
                    builder: (context, t, child) => Opacity(
                      opacity: _unit((t - _riseSeconds) / 0.35),
                      child: child,
                    ),
                    child: _BadgeText(badge: widget.badge),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFFC93C),
                          foregroundColor: const Color(0xFF1F2937),
                          textStyle: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('متابعة'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!_reduced && origin != null)
              Positioned.fill(
                child: GoldParticles(
                  clock: _clock,
                  origin: origin,
                  startAt: _riseSeconds,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

double _unit(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// Dark brand-coloured backdrop. It is dark in both themes, so the screen
/// reads the same in light and dark mode.
class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.2),
            radius: 1.1,
            colors: [Color(0x994338CA), Color(0xE60B0D2A)],
          ),
        ),
      ),
    );
  }
}

class _BadgeFace extends StatelessWidget {
  const _BadgeFace();

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: CustomPaint(painter: _BadgeArtPainter()),
    );
  }
}

/// Provisional badge artwork: gold ring, indigo centre, yellow check.
class _BadgeArtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    final ring = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFFFE08A),
            Color(0xFFB7791F),
            Color(0xFFFFF1B8),
            Color(0xFFD69E2E),
            Color(0xFFFFE08A),
          ],
        ).createShader(ring),
    );

    final inner = r * 0.82;
    canvas.drawCircle(
      c,
      inner,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF5B54E0), Color(0xFF312E81)],
        ).createShader(Rect.fromCircle(center: c, radius: inner)),
    );

    final check = Path()
      ..moveTo(c.dx - r * 0.34, c.dy + r * 0.02)
      ..lineTo(c.dx - r * 0.08, c.dy + r * 0.27)
      ..lineTo(c.dx + r * 0.36, c.dy - r * 0.25);
    canvas.drawPath(
      check,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.16
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFFFC93C),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BadgeText extends StatelessWidget {
  const _BadgeText({required this.badge});

  final BadgeDef badge;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'تم فتح شارة جديدة',
          style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Text(
          badge.name,
          style: const TextStyle(color: Color(0xFFFFD76A), fontSize: 32, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            badge.description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 16, height: 1.4),
          ),
        ),
      ],
    );
  }
}

/// Shows, one at a time, the badges that [trigger] has just earned.
/// Call it after the action's own screen has closed.
Future<void> showEarnedBadges(
  BuildContext context,
  BadgeTrigger trigger, {
  int? customerId,
}) async {
  final badges = await BadgeService.earned(trigger, customerId: customerId);
  for (final badge in badges) {
    if (!context.mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) => BadgeUnlockScreen(badge: badge),
      ),
    );
  }
}
