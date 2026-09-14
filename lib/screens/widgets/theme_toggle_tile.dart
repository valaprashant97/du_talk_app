import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_spacing.dart';
import '../../core/app_typography.dart';

class ThemeToggleTile extends StatefulWidget {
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
  State<ThemeToggleTile> createState() => _ThemeToggleTileState();
}

class _ThemeToggleTileState extends State<ThemeToggleTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final hoverBgColor =
        widget.isDark ? AppColors.darkHover : AppColors.lightHover;
    final textColor = widget.isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final iconColor =
        widget.isDark ? AppColors.warning : AppColors.primary;
    final tooltipText =
        widget.isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode';
    final labelText = widget.isDark ? 'Light Mode' : 'Dark Mode';
    final iconData =
        widget.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded;

    Widget childWidget;

    if (widget.isCollapsed) {
      childWidget = Center(
        child: Icon(
          iconData,
          size: 20,
          color: iconColor,
        ),
      );
    } else {
      childWidget = Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            Icon(
              iconData,
              size: 20,
              color: iconColor,
            ),
            AppSpacing.w12,
            Expanded(
              child: Text(
                labelText,
                style: AppTypography.navItem.copyWith(
                  color: widget.isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              widget.isDark
                  ? Icons.toggle_on_rounded
                  : Icons.toggle_off_rounded,
              size: 28,
              color: widget.isDark ? AppColors.primary : textColor,
            ),
          ],
        ),
      );
    }

    return Tooltip(
      message: tooltipText,
      preferBelow: false,
      verticalOffset: 20,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onToggle,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            height: AppSpacing.sidebarItemHeight,
            margin: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 2.0,
            ),
            decoration: BoxDecoration(
              color: _isHovered ? hoverBgColor : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: childWidget,
          ),
        ),
      ),
    );
  }
}
