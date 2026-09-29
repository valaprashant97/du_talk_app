import 'package:flutter/material.dart';

class ThemeToggleTile extends StatelessWidget {
  final bool isCollapsed;
  final bool isDark;
  final VoidCallback onToggle;

  const ThemeToggleTile({
    super.key,
    required this.isCollapsed,
    required this.isDark,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(
        isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
        size: 20,
      ),
      onPressed: onToggle,
      tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
    );
  }
}
