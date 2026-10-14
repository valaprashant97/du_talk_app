import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/progress_controller.dart';
import '../models/progress_models.dart';

class ProgressHeader extends GetView<ProgressController> {
  const ProgressHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 640;

        final titleSection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.screenTitle,
              style: AppTypography.settingsHeaderTitle.copyWith(
                color: primaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              controller.screenSubtitle,
              style: AppTypography.settingsHeaderSubtitle.copyWith(
                color: secondaryTextColor,
              ),
            ),
          ],
        );

        final periodSelector = _buildPeriodSelector(context, isDark);

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleSection,
              AppSpacing.h16,
              periodSelector,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: titleSection),
            AppSpacing.w16,
            periodSelector,
          ],
        );
      },
    );
  }

  Widget _buildPeriodSelector(BuildContext context, bool isDark) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final containerBg = isDark ? AppColors.darkCard : AppColors.lightCard;

    return Obx(() {
      final currentPeriod = controller.selectedPeriod.value;

      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: containerBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: TimePeriod.values.map((period) {
            final isSelected = currentPeriod == period;

            return _PeriodTabItem(
              period: period,
              isSelected: isSelected,
              isDark: isDark,
              onTap: () => controller.setPeriod(period),
            );
          }).toList(),
        ),
      );
    });
  }
}

class _PeriodTabItem extends StatefulWidget {
  final TimePeriod period;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _PeriodTabItem({
    required this.period,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_PeriodTabItem> createState() => _PeriodTabItemState();
}

class _PeriodTabItemState extends State<_PeriodTabItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final isSelected = widget.isSelected;

    final selectedBg =
        isDark ? AppColors.darkActiveItemBg : AppColors.primary;
    final hoverBg =
        isDark ? AppColors.darkHover : AppColors.lightActiveItemBg;

    final selectedTextColor =
        isDark ? AppColors.darkTextPrimary : Colors.white;
    final idleTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? selectedBg
                : (_isHovered ? hoverBg : Colors.transparent),
            borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
            border: isSelected
                ? Border.all(
                    color: isDark
                        ? AppColors.darkBorderSelected.withValues(alpha: 0.45)
                        : AppColors.lightBorderSelected.withValues(alpha: 0.3),
                    width: 1,
                  )
                : Border.all(color: Colors.transparent, width: 1),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            widget.period.label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected
                  ? selectedTextColor
                  : (_isHovered
                      ? (isDark ? Colors.white : AppColors.lightTextPrimary)
                      : idleTextColor),
              letterSpacing: -0.1,
            ),
          ),
        ),
      ),
    );
  }
}
