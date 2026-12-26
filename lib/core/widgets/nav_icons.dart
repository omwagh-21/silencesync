import 'package:flutter/material.dart';

/// Crisp stroke-based Lucide-style navigation icons for the 4 QuiteTime tabs:
/// Home (house), Routines (calendar-clock), Places (map-pin), Protection (shield-check).
class QuiteNavIcon extends StatelessWidget {
  final QuiteNavIconType type;
  final bool filled;
  final double size;
  final Color? color;

  const QuiteNavIcon(
    this.type, {
    super.key,
    this.filled = false,
    this.size = 22,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? IconTheme.of(context).color ?? Colors.black87;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _QuiteNavIconPainter(
          type: type,
          color: effectiveColor,
          filled: filled,
        ),
      ),
    );
  }
}

enum QuiteNavIconType { house, calendarClock, mapPin, shieldCheck }

class _QuiteNavIconPainter extends CustomPainter {
  final QuiteNavIconType type;
  final Color color;
  final bool filled;

  const _QuiteNavIconPainter({
    required this.type,
    required this.color,
    required this.filled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (filled ? 2.1 : 1.8) * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    switch (type) {
      case QuiteNavIconType.house:
        final roof = Path()
          ..moveTo(3 * s, 10.5 * s)
          ..lineTo(12 * s, 3 * s)
          ..lineTo(21 * s, 10.5 * s);
        final body = Path()
          ..moveTo(5 * s, 9.5 * s)
          ..lineTo(5 * s, 19.5 * s)
          ..quadraticBezierTo(5 * s, 21 * s, 6.5 * s, 21 * s)
          ..lineTo(17.5 * s, 21 * s)
          ..quadraticBezierTo(19 * s, 21 * s, 19 * s, 19.5 * s)
          ..lineTo(19 * s, 9.5 * s);
        if (filled) {
          final filledHome = Path()
            ..moveTo(12 * s, 3 * s)
            ..lineTo(5 * s, 9.5 * s)
            ..lineTo(5 * s, 19.5 * s)
            ..quadraticBezierTo(5 * s, 21 * s, 6.5 * s, 21 * s)
            ..lineTo(17.5 * s, 21 * s)
            ..quadraticBezierTo(19 * s, 21 * s, 19 * s, 19.5 * s)
            ..lineTo(19 * s, 9.5 * s)
            ..close();
          canvas.drawPath(filledHome, fill);
        }
        canvas.drawPath(roof, stroke);
        canvas.drawPath(body, stroke);
        final door = Path()
          ..moveTo(9.5 * s, 21 * s)
          ..lineTo(9.5 * s, 14.5 * s)
          ..lineTo(14.5 * s, 14.5 * s)
          ..lineTo(14.5 * s, 21 * s);
        canvas.drawPath(door, stroke);
        break;

      case QuiteNavIconType.calendarClock:
        final cal = RRect.fromRectAndRadius(
          Rect.fromLTWH(3 * s, 4.5 * s, 15.5 * s, 15 * s),
          Radius.circular(2.5 * s),
        );
        if (filled) canvas.drawRRect(cal, fill);
        canvas.drawRRect(cal, stroke);
        canvas.drawLine(Offset(7 * s, 2.5 * s), Offset(7 * s, 6.2 * s), stroke);
        canvas.drawLine(Offset(14.5 * s, 2.5 * s), Offset(14.5 * s, 6.2 * s), stroke);
        canvas.drawLine(Offset(3 * s, 9 * s), Offset(18.5 * s, 9 * s), stroke);
        // Clock circle bottom right
        final clockCenter = Offset(17.5 * s, 17.5 * s);
        canvas.drawCircle(
          clockCenter,
          4.6 * s,
          Paint()
            ..color = color.withValues(alpha: filled ? 0.22 : 0.12)
            ..style = PaintingStyle.fill,
        );
        canvas.drawCircle(clockCenter, 4.6 * s, stroke);
        final hand = Path()
          ..moveTo(17.5 * s, 15.2 * s)
          ..lineTo(17.5 * s, 17.6 * s)
          ..lineTo(19.2 * s, 18.6 * s);
        canvas.drawPath(hand, stroke);
        break;

      case QuiteNavIconType.mapPin:
        final pin = Path()
          ..moveTo(12 * s, 21.5 * s)
          ..cubicTo(12 * s, 21.5 * s, 19.5 * s, 15.2 * s, 19.5 * s, 10 * s)
          ..arcToPoint(
            Offset(4.5 * s, 10 * s),
            radius: Radius.circular(7.5 * s),
            clockwise: false,
          )
          ..cubicTo(4.5 * s, 15.2 * s, 12 * s, 21.5 * s, 12 * s, 21.5 * s)
          ..close();
        if (filled) canvas.drawPath(pin, fill);
        canvas.drawPath(pin, stroke);
        canvas.drawCircle(Offset(12 * s, 10 * s), 2.8 * s, stroke);
        break;

      case QuiteNavIconType.shieldCheck:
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
        final check = Path()
          ..moveTo(8.8 * s, 12.2 * s)
          ..lineTo(11.1 * s, 14.5 * s)
          ..lineTo(15.4 * s, 9.7 * s);
        canvas.drawPath(check, stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _QuiteNavIconPainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.color != color ||
      oldDelegate.filled != filled;
}
