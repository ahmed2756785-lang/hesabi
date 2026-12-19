import 'package:flutter/material.dart';

/// The حسابي logo, drawn in code so it stays sharp at any size.
/// Same geometry as assets/logo.svg (designed on a 100 x 100 grid).
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _LogoPainter()),
    );
  }
}

class _LogoPainter extends CustomPainter {
  static const _grid = 100.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _grid, size.height / _grid);

    // Background tile.
    const tile = Rect.fromLTWH(0, 0, _grid, _grid);
    canvas.drawRRect(
      RRect.fromRectAndRadius(tile, const Radius.circular(24)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2DD4BF), Color(0xFF0B5F58)],
        ).createShader(tile),
    );

    // Ledger page.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(22, 18, 48, 60),
        const Radius.circular(8),
      ),
      Paint()..color = Colors.white,
    );

    // Ledger lines.
    final line = Paint()..color = const Color(0xFF0F766E);
    _bar(canvas, 31, 32, 28, line);
    _bar(canvas, 31, 42, 22, line);
    _bar(canvas, 31, 52, 26, line);

    // Paid coin with a white ring and a check mark.
    const coinCenter = Offset(70, 68);
    canvas.drawCircle(coinCenter, 20.5, Paint()..color = Colors.white);
    final coinRect = Rect.fromCircle(center: coinCenter, radius: 17.5);
    canvas.drawCircle(
      coinCenter,
      17.5,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
        ).createShader(coinRect),
    );
    final check = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(61, 68.5)
        ..lineTo(67.5, 75)
        ..lineTo(79, 61.5),
      check,
    );

    canvas.restore();
  }

  void _bar(Canvas canvas, double x, double y, double w, Paint paint) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, 4.5),
        const Radius.circular(2.25),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
