import 'package:flutter/material.dart';

import '../wengo_theme.dart';

/// Wengo AI Guide mascot: burnt-orange location pin holding a small map,
/// cream face, waving arm, little legs/shoes and sparkles. Drawn with
/// CustomPainter so no image asset is needed.
class WengoMascot extends StatelessWidget {
  const WengoMascot({super.key, this.size = 40, this.waving = false});

  final double size;
  final bool waving;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MascotPainter(waving: waving)),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter({required this.waving});

  final bool waving;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;
    final Paint orange = Paint()..color = WengoColors.red;
    final Paint navy = Paint()..color = WengoColors.navy;
    final Paint cream = Paint()..color = const Color(0xFFFFF3E2);

    // Sparkles.
    final Paint spark = Paint()..color = const Color(0xFFF2A93B);
    for (final Offset c in <Offset>[
      Offset(s * 0.16, s * 0.20),
      Offset(s * 0.84, s * 0.14),
      Offset(s * 0.90, s * 0.34),
    ]) {
      final Path star = Path()
        ..moveTo(c.dx, c.dy - s * 0.045)
        ..lineTo(c.dx + s * 0.014, c.dy - s * 0.014)
        ..lineTo(c.dx + s * 0.045, c.dy)
        ..lineTo(c.dx + s * 0.014, c.dy + s * 0.014)
        ..lineTo(c.dx, c.dy + s * 0.045)
        ..lineTo(c.dx - s * 0.014, c.dy + s * 0.014)
        ..lineTo(c.dx - s * 0.045, c.dy)
        ..lineTo(c.dx - s * 0.014, c.dy - s * 0.014)
        ..close();
      canvas.drawPath(star, spark);
    }

    // Shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.50, s * 0.94),
        width: s * 0.42,
        height: s * 0.07,
      ),
      Paint()..color = const Color(0x1A16294D),
    );

    // Legs and shoes.
    final Paint leg = Paint()
      ..color = WengoColors.red
      ..strokeWidth = s * 0.045
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(s * 0.43, s * 0.78), Offset(s * 0.41, s * 0.88), leg);
    canvas.drawLine(Offset(s * 0.57, s * 0.78), Offset(s * 0.59, s * 0.88), leg);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(s * 0.40, s * 0.90), width: s * 0.15, height: s * 0.07),
      orange,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(s * 0.60, s * 0.90), width: s * 0.15, height: s * 0.07),
      orange,
    );

    // Arms: left holds map, right waves.
    final Paint arm = Paint()
      ..color = WengoColors.red
      ..strokeWidth = s * 0.055
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(s * 0.30, s * 0.52), Offset(s * 0.17, s * 0.62), arm);
    canvas.drawLine(
      Offset(s * 0.70, s * 0.48),
      waving ? Offset(s * 0.86, s * 0.30) : Offset(s * 0.84, s * 0.44),
      arm,
    );
    canvas.drawCircle(
      waving ? Offset(s * 0.87, s * 0.28) : Offset(s * 0.85, s * 0.43),
      s * 0.035,
      cream,
    );

    // Pin body.
    final Path pin = Path()
      ..moveTo(s * 0.50, s * 0.78)
      ..cubicTo(s * 0.42, s * 0.70, s * 0.23, s * 0.58, s * 0.23, s * 0.40)
      ..arcToPoint(
        Offset(s * 0.77, s * 0.40),
        radius: Radius.circular(s * 0.27),
        clockwise: true,
      )
      ..cubicTo(s * 0.77, s * 0.58, s * 0.58, s * 0.70, s * 0.50, s * 0.78)
      ..close();
    canvas.drawPath(pin, orange);

    // Cream face.
    canvas.drawCircle(Offset(s * 0.50, s * 0.40), s * 0.195, cream);

    // Eyes, cheeks, smile.
    canvas.drawCircle(Offset(s * 0.44, s * 0.39), s * 0.022, navy);
    canvas.drawCircle(Offset(s * 0.56, s * 0.39), s * 0.022, navy);
    final Paint cheek = Paint()..color = const Color(0xFFF3B49B);
    canvas.drawCircle(Offset(s * 0.395, s * 0.45), s * 0.028, cheek);
    canvas.drawCircle(Offset(s * 0.605, s * 0.45), s * 0.028, cheek);
    final Path smile = Path()
      ..moveTo(s * 0.455, s * 0.445)
      ..quadraticBezierTo(s * 0.50, s * 0.495, s * 0.545, s * 0.445);
    canvas.drawPath(
      smile,
      Paint()
        ..color = WengoColors.navy
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.02
        ..strokeCap = StrokeCap.round,
    );

    // Small folded map in left hand.
    canvas.save();
    canvas.translate(s * 0.13, s * 0.64);
    canvas.rotate(-0.18);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-s * 0.12, -s * 0.09, s * 0.24, s * 0.18),
        Radius.circular(s * 0.02),
      ),
      Paint()..color = Colors.white,
    );
    final Paint route = Paint()
      ..color = const Color(0xFF7FB069)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.016
      ..strokeCap = StrokeCap.round;
    final Path line = Path()
      ..moveTo(-s * 0.06, s * 0.04)
      ..quadraticBezierTo(-s * 0.01, -s * 0.04, s * 0.05, s * 0.01);
    canvas.drawPath(line, route);
    canvas.drawCircle(Offset(s * 0.055, s * 0.005), s * 0.018, orange);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) =>
      oldDelegate.waving != waving;
}
