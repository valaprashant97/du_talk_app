import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../core/typography/app_typography.dart';

class ModuleSelectorCard extends StatefulWidget {
  final PracticeModule module;
  final bool isSelected;
  final VoidCallback onTap;

  const ModuleSelectorCard({
    super.key,
    required this.module,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<ModuleSelectorCard> createState() => _ModuleSelectorCardState();
}

class _ModuleSelectorCardState extends State<ModuleSelectorCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final unselectedBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final unselectedBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final bgColor = widget.isSelected
        ? (isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg)
        : (_isHovered
            ? (isDark ? AppColors.darkHover : AppColors.lightHover)
            : unselectedBg);

    final borderColor = widget.isSelected
        ? (isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected)
        : (_isHovered
            ? (isDark ? AppColors.darkBorderHover : AppColors.lightBorderHover)
            : unselectedBorder);

    final titleColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    final descColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          constraints: const BoxConstraints(minHeight: 80),
          padding: EdgeInsets.symmetric(
            horizontal: widget.isSelected ? AppSpacing.lg - 0.5 : AppSpacing.lg,
            vertical: widget.isSelected ? AppSpacing.md - 0.5 : AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: borderColor,
              width: widget.isSelected ? 1.5 : 1,
            ),
            boxShadow: widget.isSelected
                ? [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.35)
                          : AppColors.primary.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : (_isHovered
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        )
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        )
                      ]),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: widget.isSelected
                      ? LinearGradient(
                          colors: isDark
                              ? const [AppColors.darkActiveItemBg, AppColors.primaryDark]
                              : const [AppColors.primary, AppColors.primaryDark],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  color: widget.isSelected
                      ? null
                      : (isDark ? AppColors.darkCard : AppColors.lightCard),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(
                    color: widget.isSelected
                        ? (isDark ? AppColors.darkBorderSelected.withValues(alpha: 0.5) : AppColors.primaryDark)
                        : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                ),
                child: Icon(
                  widget.module.icon,
                  size: 22,
                  color: widget.isSelected
                      ? (isDark ? AppColors.darkTextPrimary : Colors.white)
                      : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                ),
              ),

              AppSpacing.w12,

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.module.title,
                      style: AppTypography.cardTitle.copyWith(
                        color: titleColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 32),
                      child: Text(
                        widget.module.description,
                        style: AppTypography.cardSubtitle.copyWith(
                          color: descColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
