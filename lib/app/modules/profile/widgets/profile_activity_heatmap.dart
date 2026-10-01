import 'package:contribution_heatmap/contribution_heatmap.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/profile_controller.dart';

class ProfileActivityHeatmap extends GetView<ProfileController> {
  const ProfileActivityHeatmap({super.key});

  Color _getContributionColor(int count, bool isDark) {
    if (count <= 0) {
      return isDark ? const Color(0xFF181C26) : const Color(0xFFEBEDF0);
    }
    return isDark ? const Color(0xFF22C55E) : const Color(0xFF242936);
  }

  int _computeTotalColumns(DateTime minDate, DateTime maxDate) {
    final startWeekday = DateTime.monday;
    final diffStart = (minDate.weekday - startWeekday + 7) % 7;
    final firstDayAligned = DateTime.utc(
      minDate.year,
      minDate.month,
      minDate.day,
    ).subtract(Duration(days: diffStart));

    final diffEnd = (startWeekday + 6 - maxDate.weekday + 7) % 7;
    final lastDayAligned = DateTime.utc(
      maxDate.year,
      maxDate.month,
      maxDate.day,
    ).add(Duration(days: diffEnd));

    int count = 0;
    DateTime cursor = firstDayAligned;
    while (!cursor.isAfter(lastDayAligned)) {
      count++;
      cursor = cursor.add(const Duration(days: 1));
    }
    return (count / 7).ceil();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final mutedTextColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final horizontalScrollController = ScrollController();

    return Obx(() {
      final entries = controller.contributionEntries;

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- SIMPLE HEADER ---
            Text(
              'Daily Activity & Contributions',
              style: AppTypography.sectionTitle.copyWith(
                color: primaryTextColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Practice sessions and interview activities over the last 12 months',
              style: AppTypography.cardSubtitle.copyWith(
                color: secondaryTextColor,
              ),
            ),

            AppSpacing.h16,
            Divider(height: 1, thickness: 1, color: borderColor),
            AppSpacing.h12,

            // --- CONTRIBUTION HEATMAP VIEWPORT ---
            LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = constraints.maxWidth;
                final totalCols = _computeTotalColumns(
                  controller.minDate,
                  controller.maxDate,
                );

                final weekdayStyle = TextStyle(
                  fontSize: 10,
                  color: mutedTextColor,
                  fontWeight: FontWeight.w500,
                );

                final textPainter = TextPainter(
                  text: TextSpan(text: 'Wed', style: weekdayStyle),
                  textDirection: TextDirection.ltr,
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout();

                final labelWidth = textPainter.width + 8.0;
                const horizontalPadding = 8.0; // padding 4 on left and right
                final availableGridWidth =
                    availableWidth - labelWidth - horizontalPadding;

                double cellSpacing = 3.0;
                double cellSize = totalCols > 0
                    ? (availableGridWidth - (totalCols - 1) * cellSpacing) /
                        totalCols
                    : 12.0;

                if (cellSize < 12.0 || availableGridWidth <= 0) {
                  cellSize = 12.0;
                  cellSpacing = 3.0;
                } else {
                  cellSpacing = (cellSize * 0.22).clamp(3.0, 5.0);
                  cellSize = (availableGridWidth - (totalCols - 1) * cellSpacing) /
                      totalCols;
                }

                final cellRadius = (cellSize * 0.16).clamp(2.0, 4.0);

                return Scrollbar(
                  controller: horizontalScrollController,
                  thumbVisibility: false,
                  child: SingleChildScrollView(
                    controller: horizontalScrollController,
                    scrollDirection: Axis.horizontal,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: ContributionHeatmap(
                        entries: entries,
                        minDate: controller.minDate,
                        maxDate: controller.maxDate,
                        cellSize: cellSize,
                        cellSpacing: cellSpacing,
                        cellRadius: cellRadius,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 8,
                        ),
                        showMonthLabels: true,
                        weekdayLabel: WeekdayLabel.githubLike,
                        startWeekday: DateTime.monday,
                        customColorScale: (value) =>
                            _getContributionColor(value, isDark),
                        monthTextStyle: TextStyle(
                          fontSize: (cellSize * 0.85).clamp(10.0, 13.0),
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                        weekdayTextStyle: TextStyle(
                          fontSize: (cellSize * 0.8).clamp(9.0, 12.0),
                          color: mutedTextColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
    });
  }
}
