import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';

class ThemeModeCard extends StatefulWidget {
  final ThemeMode mode;
  final bool isSelected;
  final VoidCallback onTap;
  final String title;
  final String description;
  final IconData icon;

  const ThemeModeCard({
    super.key,
    required this.mode,
    required this.isSelected,
    required this.onTap,
    required this.title,
    required this.description,
    required this.icon,
  });

  @override
  State<ThemeModeCard> createState() => _ThemeModeCardState();
}

class _ThemeModeCardState extends State<ThemeModeCard> {
  bool _isHovered = false;

  Widget _buildMiniWindowPreview() {
    switch (widget.mode) {
      case ThemeMode.light:
        return _buildSolidMiniPreview(
          sidebarColor: AppColors.lightSidebar,
          bodyColor: AppColors.lightBackground,
          cardColor: AppColors.lightCard,
          borderColor: AppColors.lightBorder,
          accentColor: AppColors.primary,
        );
      case ThemeMode.dark:
        return _buildSolidMiniPreview(
          sidebarColor: AppColors.darkSidebar,
          bodyColor: AppColors.darkBackground,
          cardColor: AppColors.darkCard,
          borderColor: AppColors.darkBorder,
          accentColor: AppColors.primary,
        );
      case ThemeMode.system:
        return _buildSystemSplitPreview();
    }
  }

  Widget _buildSolidMiniPreview({
    required Color sidebarColor,
    required Color bodyColor,
    required Color cardColor,
    required Color borderColor,
    required Color accentColor,
  }) {
    return Container(
      height: 68,
      decoration: BoxDecoration(
        color: bodyColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: borderColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Container(
            width: 32,
            color: sidebarColor,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 14,
                  height: 4,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 18,
                  height: 3,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 16,
                  height: 3,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
          Container(width: 1, color: borderColor),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(6.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 18,
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: borderColor, width: 0.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          height: 18,
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: borderColor, width: 0.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSystemSplitPreview() {
    return Container(
      height: 68,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: widget.isSelected ? AppColors.primary : AppColors.darkBorder,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: Container(
              color: AppColors.lightBackground,
              child: Row(
                children: [
                  Container(
                    width: 20,
                    color: AppColors.lightSidebar,
                    padding: const EdgeInsets.all(4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 10,
                          height: 3,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 8,
                          height: 2,
                          color: AppColors.lightBorder,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 26,
                            height: 4,
                            color: AppColors.lightTextSecondary,
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppColors.lightCard,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(width: 1.5, color: AppColors.primary),
          Expanded(
            child: Container(
              color: AppColors.darkBackground,
              child: Row(
                children: [
                  Container(
                    width: 20,
                    color: AppColors.darkSidebar,
                    padding: const EdgeInsets.all(4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 10,
                          height: 3,
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 8,
                          height: 2,
                          color: AppColors.darkBorder,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 26,
                            height: 4,
                            color: AppColors.darkTextSecondary,
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppColors.darkCard,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final baseBorderColor =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final hoverBg = isDark ? AppColors.darkHover : AppColors.lightHover;

    final selectedAccent =
        isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected;
    final hoverBorderColor =
        isDark ? AppColors.darkBorderHover : AppColors.lightBorderHover;

    final borderColor = widget.isSelected
        ? selectedAccent
        : (_isHovered
            ? hoverBorderColor
            : baseBorderColor);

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
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: widget.isSelected
                ? (isDark
                    ? AppColors.darkActiveItemBg
                    : AppColors.lightActiveItemBg)
                : (_isHovered ? hoverBg : cardBg),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: borderColor,
              width: widget.isSelected ? 1.5 : 1,
            ),
            boxShadow: widget.isSelected
                ? [
                    BoxShadow(
                      color: selectedAccent.withValues(alpha: isDark ? 0.15 : 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMiniWindowPreview(),
              AppSpacing.h12,
              Row(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.isSelected
                            ? selectedAccent
                            : (isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted),
                        width: 2,
                      ),
                      color: widget.isSelected
                          ? selectedAccent
                          : Colors.transparent,
                    ),
                    child: widget.isSelected
                        ? Center(
                            child: Icon(
                              Icons.check,
                              size: 12,
                              color: isDark
                                  ? AppColors.darkBackground
                                  : Colors.white,
                            ),
                          )
                        : null,
                  ),
                  AppSpacing.w8,
                  Icon(
                    widget.icon,
                    size: 16,
                    color: widget.isSelected
                        ? selectedAccent
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                  ),
                  AppSpacing.w8,
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTypography.cardTitle.copyWith(
                        color: widget.isSelected
                            ? (isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary)
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary),
                        fontWeight: widget.isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 26),
                child: Text(
                  widget.description,
                  style: AppTypography.cardSubtitle.copyWith(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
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
