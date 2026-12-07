import 'package:flutter/material.dart';

import '../wengo_theme.dart';

/// The assistant character, drawn with a CustomPainter so the app needs no
/// image asset. Replace this file with the real mascot image when the design is
/// final: everything else only uses `WengoMascot(size: ...)`.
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

  static const Color _shadow = Color(0x1A12203C);
  static const Color _feet = Color(0xD912203C);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;

    // Shadow under the character.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.50, s * 0.91),
        width: s * 0.48,
        height: s * 0.09,
      ),
      Paint()..color = _shadow,
    );

    // Body: a soft rounded blob.
    final Paint body = Paint()..color = WengoColors.red;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.20, s * 0.12, s * 0.60, s * 0.64),
        Radius.circular(s * 0.30),
      ),
      body,
    );

    // Arms.
    final Paint arm = Paint()
      ..color = WengoColors.red
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(s * 0.235, s * 0.50),
      Offset(s * 0.115, s * 0.40),
      arm,
    );
    canvas.drawLine(
      Offset(s * 0.765, s * 0.50),
      waving ? Offset(s * 0.885, s * 0.22) : Offset(s * 0.885, s * 0.40),
      arm,
    );

    // Eyes.
    final Paint white = Paint()..color = Colors.white;
    final Paint pupil = Paint()..color = WengoColors.navy;
    canvas.drawCircle(Offset(s * 0.41, s * 0.43), s * 0.066, white);
    canvas.drawCircle(Offset(s * 0.59, s * 0.43), s * 0.066, white);
    canvas.drawCircle(Offset(s * 0.42, s * 0.44), s * 0.032, pupil);
    canvas.drawCircle(Offset(s * 0.60, s * 0.44), s * 0.032, pupil);

    // Smile.
    final Path smile = Path()
      ..moveTo(s * 0.445, s * 0.555)
      ..quadraticBezierTo(s * 0.50, s * 0.615, s * 0.555, s * 0.555);
    canvas.drawPath(
      smile,
      Paint()
        ..color = WengoColors.navy
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.028
        ..strokeCap = StrokeCap.round,
    );

    // Feet.
    final Paint feet = Paint()..color = _feet;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.40, s * 0.79),
        width: s * 0.16,
        height: s * 0.10,
      ),
      feet,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.60, s * 0.79),
        width: s * 0.16,
        height: s * 0.10,
      ),
      feet,
    );
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) =>
      oldDelegate.waving != waving;
}
