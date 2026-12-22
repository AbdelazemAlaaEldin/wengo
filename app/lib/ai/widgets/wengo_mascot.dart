import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../wengo_theme.dart';

/// Wengo AI Guide mascot, simplified: a burnt-orange location pin with a
/// cream face, simple orange arms with round orange hands (like its legs),
/// orange legs and shoes, and yellow sparkles. No map or backpack.
/// Drawn with CustomPainter so no image asset is needed.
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

  static const Color _pinOrange = Color(0xFFD94F26);
  static const Color _pinDark = Color(0xFFB93A18);
  static const Color _faceCream = Color(0xFFFFF6E8);
  static const Color _cheekPink = Color(0xFFF4A9A0);
  static const Color _sparkleYellow = Color(0xFFF6B73C);
  static const Color _shoeOrange = Color(0xFFE4572E);

  @override
  void paint(Canvas canvas, Size size) {
    // Inset the whole drawing well inside the widget bounds so the hands,
    // sparkles and shoes are never clipped at the edges.
    const double inset = 0.07;
    final double s = size.shortestSide * (1 - inset * 2);
    final double ox = (size.width - s) / 2;
    final double oy = (size.height - s) / 2;
    Offset p(double x, double y) => Offset(ox + s * x, oy + s * y);

    _drawShadow(canvas, s, p);
    _drawSparkles(canvas, s, p);
    _drawArms(canvas, s, p);
    _drawLegsAndShoes(canvas, s, p);
    _drawPinBody(canvas, s, p);
    _drawFace(canvas, s, p);
    _drawHands(canvas, s, p);
  }

  void _drawShadow(Canvas canvas, double s, Offset Function(double, double) p) {
    canvas.drawOval(
      Rect.fromCenter(center: p(0.50, 0.94), width: s * 0.46, height: s * 0.05),
      Paint()..color = const Color(0xFFE8D3AC).withValues(alpha: 0.75),
    );
  }

  void _sparkle(Canvas canvas, Offset c, double r) {
    final Path star = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy - r * 0.18, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy + r * 0.18, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy + r * 0.18, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy - r * 0.18, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(star, Paint()..color = _sparkleYellow);
  }

  void _drawSparkles(Canvas canvas, double s, Offset Function(double, double) p) {
    _sparkle(canvas, p(0.14, 0.18), s * 0.055);
    _sparkle(canvas, p(0.86, 0.14), s * 0.045);
    _sparkle(canvas, p(0.90, 0.34), s * 0.032);
  }

  /// Simple orange limb, same style for arms and legs.
  void _limb(Canvas canvas, double s, Path path) {
    canvas.drawPath(
      path,
      Paint()
        ..color = _pinOrange
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.045
        ..strokeCap = StrokeCap.round,
    );
  }

  Offset get _leftHand => const Offset(0.20, 0.30);
  Offset _rightHand() => waving ? const Offset(0.80, 0.24) : const Offset(0.80, 0.30);

  void _drawArms(Canvas canvas, double s, Offset Function(double, double) p) {
    final Offset lh = _leftHand;
    final Offset rh = _rightHand();
    // Left arm raised out to the side.
    _limb(
      canvas,
      s,
      Path()
        ..moveTo(p(0.32, 0.46).dx, p(0.32, 0.46).dy)
        ..quadraticBezierTo(
          p(0.22, 0.42).dx, p(0.22, 0.42).dy,
          p(lh.dx, lh.dy).dx, p(lh.dx, lh.dy).dy,
        ),
    );
    // Right arm raised, waving.
    _limb(
      canvas,
      s,
      Path()
        ..moveTo(p(0.68, 0.46).dx, p(0.68, 0.46).dy)
        ..quadraticBezierTo(
          p(0.78, 0.42).dx, p(0.78, 0.42).dy,
          p(rh.dx, rh.dy).dx, p(rh.dx, rh.dy).dy,
        ),
    );
  }

  void _drawHands(Canvas canvas, double s, Offset Function(double, double) p) {
    // Round orange hands, fully inside the bounds.
    final Offset lh = _leftHand;
    final Offset rh = _rightHand();
    canvas.drawCircle(p(lh.dx, lh.dy), s * 0.045, Paint()..color = _pinOrange);
    canvas.drawCircle(p(rh.dx, rh.dy), s * 0.045, Paint()..color = _pinOrange);
  }

  void _shoe(
    Canvas canvas,
    double s,
    Offset Function(double, double) p,
    double cx,
    double cy,
  ) {
    final Rect shoeRect = Rect.fromCenter(
      center: p(cx, cy),
      width: s * 0.18,
      height: s * 0.08,
    );
    canvas.drawOval(shoeRect, Paint()..color = _shoeOrange);
    canvas.drawOval(
      Rect.fromCenter(
        center: p(cx + 0.01, cy + 0.018),
        width: s * 0.13,
        height: s * 0.034,
      ),
      Paint()..color = const Color(0xFFF7C8A8),
    );
  }

  void _drawLegsAndShoes(Canvas canvas, double s, Offset Function(double, double) p) {
    _limb(
      canvas,
      s,
      Path()
        ..moveTo(p(0.44, 0.70).dx, p(0.44, 0.70).dy)
        ..lineTo(p(0.40, 0.86).dx, p(0.40, 0.86).dy),
    );
    _limb(
      canvas,
      s,
      Path()
        ..moveTo(p(0.56, 0.70).dx, p(0.56, 0.70).dy)
        ..lineTo(p(0.60, 0.86).dx, p(0.60, 0.86).dy),
    );
    _shoe(canvas, s, p, 0.39, 0.895);
    _shoe(canvas, s, p, 0.61, 0.895);
  }

  void _drawPinBody(Canvas canvas, double s, Offset Function(double, double) p) {
    // Round pin head tapering to a soft point above the legs.
    final Path pin = Path()
      ..moveTo(p(0.50, 0.74).dx, p(0.50, 0.74).dy)
      ..cubicTo(
        p(0.42, 0.66).dx, p(0.42, 0.66).dy,
        p(0.26, 0.55).dx, p(0.26, 0.55).dy,
        p(0.26, 0.38).dx, p(0.26, 0.38).dy,
      )
      ..arcToPoint(
        p(0.74, 0.38),
        radius: Radius.circular(s * 0.24),
        clockwise: true,
      )
      ..cubicTo(
        p(0.74, 0.55).dx, p(0.74, 0.55).dy,
        p(0.58, 0.66).dx, p(0.58, 0.66).dy,
        p(0.50, 0.74).dx, p(0.50, 0.74).dy,
      )
      ..close();
    canvas.drawPath(pin, Paint()..color = _pinOrange);

    // Glossy highlight arc on the upper left of the head.
    canvas.drawArc(
      Rect.fromCircle(center: p(0.50, 0.38), radius: s * 0.215),
      math.pi * 1.08,
      math.pi * 0.34,
      false,
      Paint()
        ..color = const Color(0xFFF2A08C).withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.018
        ..strokeCap = StrokeCap.round,
    );

    // Soft darker edge along the lower right.
    final Path shade = Path()
      ..moveTo(p(0.50, 0.74).dx, p(0.50, 0.74).dy)
      ..cubicTo(
        p(0.58, 0.66).dx, p(0.58, 0.66).dy,
        p(0.74, 0.55).dx, p(0.74, 0.55).dy,
        p(0.74, 0.42).dx, p(0.74, 0.42).dy,
      );
    canvas.drawPath(
      shade,
      Paint()
        ..color = _pinDark.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.011
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawFace(Canvas canvas, double s, Offset Function(double, double) p) {
    canvas.drawCircle(p(0.50, 0.38), s * 0.175, Paint()..color = _faceCream);

    // Navy dot eyes.
    canvas.drawCircle(p(0.445, 0.39), s * 0.018, Paint()..color = WengoColors.navy);
    canvas.drawCircle(p(0.555, 0.39), s * 0.018, Paint()..color = WengoColors.navy);

    // Pink cheeks.
    canvas.drawCircle(p(0.395, 0.445), s * 0.029, Paint()..color = _cheekPink);
    canvas.drawCircle(p(0.605, 0.445), s * 0.029, Paint()..color = _cheekPink);

    // Small smile.
    final Path smile = Path()
      ..moveTo(p(0.462, 0.44).dx, p(0.462, 0.44).dy)
      ..quadraticBezierTo(
        p(0.50, 0.48).dx, p(0.50, 0.48).dy,
        p(0.538, 0.44).dx, p(0.538, 0.44).dy,
      );
    canvas.drawPath(
      smile,
      Paint()
        ..color = WengoColors.navy
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.013
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) =>
      oldDelegate.waving != waving;
}
