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
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Obx(() {
      final profile = controller.profile.value;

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
                  IconButton(
                    icon: Icon(
                      Icons.edit_note_rounded,
                      color: secondaryTextColor,
                      size: 22,
                    ),
                    tooltip: 'Modify records',
                    onPressed: controller.openEditProfileDialog,
                  ),
                ],
              ),
            ),

            Divider(
              height: 1,
              thickness: 1,
              color: borderColor,
            ),

            // Profile Information 2-Column Grid Rows
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                children: [
                  // Row 1: First Name & Last Name
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: ProfileInfoTile(
                          icon: Icons.person_outline_rounded,
                          label: 'First Name',
                          value: profile.firstName.isNotEmpty
                              ? profile.firstName
                              : 'Not set',
                          showDivider: false,
                        ),
                      ),
                      Expanded(
                        child: ProfileInfoTile(
                          icon: Icons.person_outline_rounded,
                          label: 'Last Name',
                          value: profile.lastName.isNotEmpty
                              ? profile.lastName
                              : 'Not set',
                          showDivider: false,
                        ),
                      ),
                    ],
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: AppSpacing.lg,
                    endIndent: AppSpacing.lg,
                    color: borderColor,
                  ),

                  // Row 2: Programme & Sem
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: ProfileInfoTile(
                          icon: Icons.school_outlined,
                          label: 'Programme',
                          value: profile.programme.isNotEmpty
                              ? profile.programme
                              : 'Not Specified',
                          showDivider: false,
                        ),
                      ),
                      Expanded(
                        child: ProfileInfoTile(
                          icon: Icons.auto_stories_outlined,
                          label: 'Sem',
                          value: profile.semester.isNotEmpty
                              ? profile.semester
                              : '-',
                          showDivider: false,
                        ),
                      ),
                    ],
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: AppSpacing.lg,
                    endIndent: AppSpacing.lg,
                    color: borderColor,
                  ),

                  // Row 3: Batch & En No.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: ProfileInfoTile(
                          icon: Icons.group_work_outlined,
                          label: 'Batch',
                          value:
                              profile.batch.isNotEmpty ? profile.batch : '-',
                          showDivider: false,
                        ),
                      ),
                      Expanded(
                        child: ProfileInfoTile(
                          icon: Icons.badge_outlined,
                          label: 'En No.',
                          value: profile.enrollmentNo.isNotEmpty
                              ? profile.enrollmentNo
                              : 'Not Set',
                          showDivider: false,
                        ),
                      ),
                    ],
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: AppSpacing.lg,
                    endIndent: AppSpacing.lg,
                    color: borderColor,
                  ),

                  // Row 4: Roll No. & Email
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: ProfileInfoTile(
                          icon: Icons.format_list_numbered_rounded,
                          label: 'Roll No.',
                          value:
                              profile.rollNo.isNotEmpty ? profile.rollNo : '-',
                          showDivider: false,
                        ),
                      ),
                      Expanded(
                        child: ProfileInfoTile(
                          icon: Icons.mail_outline_rounded,
                          label: 'Email',
                          value: profile.email.isNotEmpty
                              ? profile.email
                              : 'Not set',
                          showDivider: false,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
