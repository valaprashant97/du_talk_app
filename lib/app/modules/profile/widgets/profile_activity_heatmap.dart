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
            Scrollbar(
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
                    cellSize: 12.0,
                    cellSpacing: 3.0,
                    cellRadius: 2.0,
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
                      fontSize: 11,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    weekdayTextStyle: TextStyle(
                      fontSize: 10,
                      color: mutedTextColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}
