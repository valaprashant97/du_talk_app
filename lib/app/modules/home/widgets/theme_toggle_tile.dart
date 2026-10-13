import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';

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
    final iconColor =
        widget.isDark ? AppColors.warning : AppColors.lightTextSecondary;
    final tooltipMessage =
        widget.isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode';

    if (!widget.isCollapsed) {
      return MouseRegion(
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
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              color: _isHovered ? hoverBgColor : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Row(
              children: [
                Icon(
                  widget.isDark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  size: 20,
                  color: iconColor,
                ),
                AppSpacing.w12,
                Expanded(
                  child: Text(
                    widget.isDark ? 'Light Mode' : 'Dark Mode',
                    style: AppTypography.navItem.copyWith(
                      color: widget.isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Tooltip(
      message: tooltipMessage,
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
            child: Center(
              child: Icon(
                widget.isDark
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                size: 20,
                color: iconColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
