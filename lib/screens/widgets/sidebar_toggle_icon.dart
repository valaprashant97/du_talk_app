import 'package:flutter/material.dart';

/// A custom pixel-perfect desktop sidebar toggle icon matching modern desktop
/// app standards (rounded rectangle with a left sidebar panel divider).
class SidebarToggleIcon extends StatelessWidget {
  final double size;
  final Color? color;
  final double strokeWidth;

  const SidebarToggleIcon({
    super.key,
    this.size = 20.0,
    this.color,
    this.strokeWidth = 1.6,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        color ?? Theme.of(context).iconTheme.color ?? Colors.white;

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SidebarToggleIconPainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _SidebarToggleIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _SidebarToggleIconPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final halfStroke = strokeWidth / 2;
    final w = size.width;
    final h = size.height;

    // Outer rounded rectangle
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        halfStroke,
        halfStroke,
        w - strokeWidth,
        h - strokeWidth,
      ),
      Radius.circular(size.width * 0.22),
    );
    canvas.drawRRect(rrect, paint);

    // Vertical divider separating the sidebar pane from the main canvas (~35% width)
    final dividerX = w * 0.36;
    canvas.drawLine(
      Offset(dividerX, halfStroke),
      Offset(dividerX, h - halfStroke),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _SidebarToggleIconPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
