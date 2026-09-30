import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/profile_controller.dart';
import 'profile_info_tile.dart';

class ProfileDetailsSection extends GetView<ProfileController> {
  const ProfileDetailsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryTextColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Obx(() {
      return Container(
        width: double.infinity,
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
            // Section Card Header
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Student Information',
                          style: AppTypography.sectionTitle.copyWith(
                            color: primaryTextColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Official academic records and enrollment details',
                          style: AppTypography.cardSubtitle.copyWith(
                            color: secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.primary.withValues(alpha: 0.15)
                          : AppColors.primaryMuted,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.15),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 12,
                          color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Read-Only',
                          style: AppTypography.badgeText.copyWith(
                            fontSize: 11,
                            color: isDark
                                ? AppColors.primaryLight
                                : AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Divider(
              height: 1,
              thickness: 1,
              color: borderColor,
            ),

            // Profile Information Rows
            ProfileInfoTile(
              icon: Icons.person_outline_rounded,
              label: 'Full Name',
              value: controller.fullName,
            ),
            ProfileInfoTile(
              icon: Icons.school_outlined,
              label: 'Programme',
              value: controller.programme,
            ),
            ProfileInfoTile(
              icon: Icons.badge_outlined,
              label: 'En No.',
              value: controller.enrollmentNo,
            ),
            ProfileInfoTile(
              icon: Icons.auto_stories_outlined,
              label: 'Sem',
              value: controller.semester,
            ),
            ProfileInfoTile(
              icon: Icons.group_work_outlined,
              label: 'Batch',
              value: controller.batch,
            ),
            ProfileInfoTile(
              icon: Icons.format_list_numbered_rounded,
              label: 'Roll No.',
              value: controller.rollNo,
              showDivider: false,
            ),
          ],
        ),
      );
    });
  }
}
