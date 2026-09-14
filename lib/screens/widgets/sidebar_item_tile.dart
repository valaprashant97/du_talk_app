import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_constants.dart';
import '../../core/app_spacing.dart';
import '../../core/app_typography.dart';

class SidebarItemTile extends StatefulWidget {
  final SidebarTab tab;
  final bool isSelected;
  final bool isCollapsed;
  final VoidCallback onTap;

  const SidebarItemTile({
    super.key,
    required this.tab,
    required this.isSelected,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  State<SidebarItemTile> createState() => _SidebarItemTileState();
}

class _SidebarItemTileState extends State<SidebarItemTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    final activeBgColor = isDark
        ? AppColors.darkActiveItemBg
        : AppColors.lightActiveItemBg;
    final hoverBgColor = isDark ? AppColors.darkHover : AppColors.lightHover;
    final idleTextColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    if (widget.isCollapsed) {
      return Tooltip(
        message: widget.tab.label,
        preferBelow: false,
        verticalOffset: 20,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: GestureDetector(
            onTap: widget.onTap,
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
                color: widget.isSelected
                    ? activeBgColor
                    : (_isHovered ? hoverBgColor : Colors.transparent),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(
                  color: widget.isSelected
                      ? (isDark
                          ? AppColors.primary.withValues(alpha: 0.3)
                          : AppColors.primary.withValues(alpha: 0.2))
                      : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Center(
                child: Icon(
                  widget.isSelected ? widget.tab.icon : widget.tab.outlinedIcon,
                  size: 20,
                  color: widget.isSelected ? primaryColor : idleTextColor,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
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
            color: widget.isSelected
                ? activeBgColor
                : (_isHovered ? hoverBgColor : Colors.transparent),
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(
              color: widget.isSelected
                  ? (isDark
                      ? AppColors.primary.withValues(alpha: 0.3)
                      : AppColors.primary.withValues(alpha: 0.2))
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              if (widget.isSelected)
                Container(
                  width: 3.5,
                  height: 18,
                  margin: const EdgeInsets.only(right: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                ),
              Icon(
                widget.isSelected ? widget.tab.icon : widget.tab.outlinedIcon,
                size: 20,
                color: widget.isSelected ? primaryColor : idleTextColor,
              ),
              AppSpacing.w12,
              Expanded(
                child: Text(
                  widget.tab.label,
                  style: (widget.isSelected
                          ? AppTypography.navItemActive
                          : AppTypography.navItem)
                      .copyWith(
                    color: widget.isSelected
                        ? (isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary)
                        : idleTextColor,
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
}
