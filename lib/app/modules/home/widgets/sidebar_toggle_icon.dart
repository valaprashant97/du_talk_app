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
    return Icon(
      Icons.menu_open_rounded,
      size: size,
      color: color,
    );
  }
}
