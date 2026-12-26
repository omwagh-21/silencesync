import 'package:flutter/material.dart';

/// A small, shared icon language for QuietTime's main product modules.
///
/// All marks use the same rounded stroke and optional soft fill, so navigation,
/// sound controls, and status cards read as one visual system.
enum BrandModuleIconType {
  home,
  routines,
  places,
  protection,
  normal,
  vibrate,
  silent,
  activity,
  settings,
  flip,
}

class BrandModuleIcon extends StatelessWidget {
  final BrandModuleIconType type;
  final Color color;
  final double size;
  final bool filled;

  const BrandModuleIcon(
    this.type, {
    super.key,
    required this.color,
    this.size = 22,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _BrandModuleIconPainter(type: type, color: color, filled: filled),
        ),
      );
}

class _BrandModuleIconPainter extends CustomPainter {
  final BrandModuleIconType type;
  final Color color;
  final bool filled;

  const _BrandModuleIconPainter({
    required this.type,
    required this.color,
    required this.filled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (filled ? 2.15 : 1.85) * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1 * s, y1 * s), Offset(x2 * s, y2 * s), stroke);

    switch (type) {
      case BrandModuleIconType.home:
        final house = Path()
          ..moveTo(3.5 * s, 10.5 * s)
          ..lineTo(12 * s, 3.5 * s)
          ..lineTo(20.5 * s, 10.5 * s)
          ..lineTo(20.5 * s, 19 * s)
          ..quadraticBezierTo(20.5 * s, 20.5 * s, 19 * s, 20.5 * s)
          ..lineTo(5 * s, 20.5 * s)
          ..quadraticBezierTo(3.5 * s, 20.5 * s, 3.5 * s, 19 * s)
          ..close();
        if (filled) canvas.drawPath(house, fill);
        canvas.drawPath(house, stroke);
        line(9.2, 20.5, 9.2, 14.6);
        line(14.8, 20.5, 14.8, 14.6);
        line(9.2, 14.6, 14.8, 14.6);

      case BrandModuleIconType.routines:
        final calendar = RRect.fromRectAndRadius(
          Rect.fromLTWH(3 * s, 4.8 * s, 15.4 * s, 14.7 * s),
          Radius.circular(2.5 * s),
        );
        if (filled) canvas.drawRRect(calendar, fill);
        canvas.drawRRect(calendar, stroke);
        line(7, 2.6, 7, 6.7);
        line(14.5, 2.6, 14.5, 6.7);
        line(3, 9.1, 18.4, 9.1);
        canvas.drawCircle(Offset(17.3 * s, 17.2 * s), 4.5 * s, fill);
        canvas.drawCircle(Offset(17.3 * s, 17.2 * s), 4.5 * s, stroke);
        line(17.3, 14.9, 17.3, 17.4);
        line(17.3, 17.4, 19.1, 18.5);

      case BrandModuleIconType.places:
        final pin = Path()
          ..moveTo(12 * s, 21.5 * s)
          ..cubicTo(12 * s, 21.5 * s, 19.5 * s, 15.2 * s, 19.5 * s, 10 * s)
          ..arcToPoint(Offset(4.5 * s, 10 * s), radius: Radius.circular(7.5 * s), clockwise: false)
          ..cubicTo(4.5 * s, 15.2 * s, 12 * s, 21.5 * s, 12 * s, 21.5 * s)
          ..close();
        if (filled) canvas.drawPath(pin, fill);
        canvas.drawPath(pin, stroke);
        canvas.drawCircle(Offset(12 * s, 10 * s), 2.65 * s, stroke);

      case BrandModuleIconType.protection:
        final shield = Path()
          ..moveTo(12 * s, 2.5 * s)
          ..lineTo(19.5 * s, 5.5 * s)
          ..lineTo(19.5 * s, 11.5 * s)
          ..cubicTo(19.5 * s, 16.5 * s, 16.2 * s, 19.9 * s, 12 * s, 21.5 * s)
          ..cubicTo(7.8 * s, 19.9 * s, 4.5 * s, 16.5 * s, 4.5 * s, 11.5 * s)
          ..lineTo(4.5 * s, 5.5 * s)
          ..close();
        if (filled) canvas.drawPath(shield, fill);
        canvas.drawPath(shield, stroke);
        line(8.8, 12.1, 11.1, 14.4);
        line(11.1, 14.4, 15.4, 9.7);

      case BrandModuleIconType.normal:
        final bell = Path()
          ..moveTo(6.2 * s, 16.7 * s)
          ..lineTo(8 * s, 14.4 * s)
          ..lineTo(8 * s, 10.4 * s)
          ..cubicTo(8 * s, 6.5 * s, 10.1 * s, 4.3 * s, 12 * s, 4.3 * s)
          ..cubicTo(13.9 * s, 4.3 * s, 16 * s, 6.5 * s, 16 * s, 10.4 * s)
          ..lineTo(16 * s, 14.4 * s)
          ..lineTo(17.8 * s, 16.7 * s)
          ..close();
        if (filled) canvas.drawPath(bell, fill);
        canvas.drawPath(bell, stroke);
        line(9.8, 19.1, 14.2, 19.1);

      case BrandModuleIconType.vibrate:
        final phone = RRect.fromRectAndRadius(
          Rect.fromLTWH(8 * s, 3.5 * s, 8 * s, 17 * s),
          Radius.circular(2 * s),
        );
        if (filled) canvas.drawRRect(phone, fill);
        canvas.drawRRect(phone, stroke);
        line(10.5, 6, 13.5, 6);
        line(10.5, 18, 13.5, 18);
        line(4.6, 8.2, 2.8, 10);
        line(2.8, 10, 4.6, 11.8);
        line(19.4, 8.2, 21.2, 10);
        line(21.2, 10, 19.4, 11.8);

      case BrandModuleIconType.silent:
        final bell = Path()
          ..moveTo(6.2 * s, 16.7 * s)
          ..lineTo(8 * s, 14.4 * s)
          ..lineTo(8 * s, 10.4 * s)
          ..cubicTo(8 * s, 6.5 * s, 10.1 * s, 4.3 * s, 12 * s, 4.3 * s)
          ..cubicTo(13.9 * s, 4.3 * s, 16 * s, 6.5 * s, 16 * s, 10.4 * s)
          ..lineTo(16 * s, 14.4 * s)
          ..lineTo(17.8 * s, 16.7 * s)
          ..close();
        if (filled) canvas.drawPath(bell, fill);
        canvas.drawPath(bell, stroke);
        line(3.6, 3.6, 20.4, 20.4);

      case BrandModuleIconType.activity:
        line(4, 19.5, 4, 15.5);
        line(10, 19.5, 10, 10.7);
        line(16, 19.5, 16, 5.2);
        line(20, 19.5, 3, 19.5);
        if (filled) {
          canvas.drawCircle(Offset(4 * s, 15.5 * s), 1.4 * s, fill);
          canvas.drawCircle(Offset(10 * s, 10.7 * s), 1.4 * s, fill);
          canvas.drawCircle(Offset(16 * s, 5.2 * s), 1.4 * s, fill);
        }

      case BrandModuleIconType.settings:
        line(4, 6, 20, 6);
        line(4, 12, 20, 12);
        line(4, 18, 20, 18);
        canvas.drawCircle(Offset(9 * s, 6 * s), 2 * s, fill);
        canvas.drawCircle(Offset(9 * s, 6 * s), 2 * s, stroke);
        canvas.drawCircle(Offset(15 * s, 12 * s), 2 * s, fill);
        canvas.drawCircle(Offset(15 * s, 12 * s), 2 * s, stroke);
        canvas.drawCircle(Offset(11 * s, 18 * s), 2 * s, fill);
        canvas.drawCircle(Offset(11 * s, 18 * s), 2 * s, stroke);

      case BrandModuleIconType.flip:
        canvas.save();
        canvas.translate(12 * s, 12 * s);
        canvas.rotate(-0.62);
        canvas.translate(-12 * s, -12 * s);
        final phone = RRect.fromRectAndRadius(
          Rect.fromLTWH(8.2 * s, 3.2 * s, 7.6 * s, 17.6 * s),
          Radius.circular(1.8 * s),
        );
        if (filled) canvas.drawRRect(phone, fill);
        canvas.drawRRect(phone, stroke);
        canvas.restore();
        final arrow = Path()
          ..moveTo(4 * s, 8 * s)
          ..cubicTo(5.4 * s, 4.7 * s, 9.1 * s, 2.5 * s, 12.7 * s, 2.9 * s)
          ..lineTo(10.8 * s, 1.7 * s)
          ..moveTo(12.7 * s, 2.9 * s)
          ..lineTo(11.1 * s, 4.7 * s);
        canvas.drawPath(arrow, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _BrandModuleIconPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color || oldDelegate.filled != filled;
}
