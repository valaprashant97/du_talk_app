import 'package:flutter/material.dart';

class SidebarToggleIcon extends StatelessWidget {
  final double size;
  final Color color;

  const SidebarToggleIcon({
    super.key,
    this.size = 20,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: CustomPaint(
          size: Size(size, size * 0.9),
          painter: _SidebarToggleIconPainter(color: color),
        ),
      ),
    );
  }
}

class _SidebarToggleIconPainter extends CustomPainter {
  final Color color;

  _SidebarToggleIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = (size.width * 0.09).clamp(1.5, 2.2);
    final cornerRadius = size.width * 0.22;

    final borderPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final halfStroke = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      halfStroke,
      halfStroke,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );

    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(cornerRadius),
    );

    // Outer rounded container
    canvas.drawRRect(rrect, borderPaint);

    // Left sidebar divider line (at ~32% from the left)
    final dividerX = rect.left + rect.width * 0.32;
    canvas.drawLine(
      Offset(dividerX, rect.top),
      Offset(dividerX, rect.bottom),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SidebarToggleIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
