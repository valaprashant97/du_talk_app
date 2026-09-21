import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/session_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_spacing.dart';
import '../settings_card.dart';
import 'desktop_form_components.dart';
import 'session_bottom_bar.dart';

/// Dynamic configuration form for "Mock Interview" practice mode.
class MockInterviewForm extends GetView<SessionController> {
  const MockInterviewForm({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mock Interview Configuration',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Customize role, skills, education and interview parameters for AI evaluation',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),

          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // 2-Column Responsive Desktop Grid: Education, Type, Role, Company
          LayoutBuilder(
            builder: (context, constraints) {
              final isTwoColumn = constraints.maxWidth >= 600;

              final educationField = Obx(
                () => DesktopDropdownField<String>(
                  label: 'Education / Course',
                  leadingIcon: Icons.school_rounded,
                  value: controller.selectedEducation.value,
                  items: SessionController.educationOptions.map((course) {
                    return DropdownMenuItem<String>(
                      value: course,
                      child: Text(course),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setEducation(val);
                  },
                ),
              );

              final interviewTypeField = Obx(
                () => DesktopDropdownField<InterviewType>(
                  label: 'Interview Type',
                  leadingIcon: Icons.category_rounded,
                  value: controller.selectedInterviewType.value,
                  items: InterviewType.values.map((type) {
                    return DropdownMenuItem<InterviewType>(
                      value: type,
                      child: Text(type.label),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setInterviewType(val);
                  },
                ),
              );

              final targetRoleField = Obx(
                () => DesktopDropdownField<String>(
                  label: 'Target Job Role',
                  leadingIcon: Icons.work_outline_rounded,
                  value: controller.targetJobRole.value,
                  items: SessionController.targetJobRoles.map((role) {
                    return DropdownMenuItem<String>(
                      value: role,
                      child: Text(role),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setTargetJobRole(val);
                  },
                ),
              );

              final targetCompanyField = DesktopTextField(
                label: 'Target Company (Optional)',
                hintText: 'e.g. Google, Microsoft, Startup, TCS',
                leadingIcon: Icons.apartment_rounded,
                controller: controller.targetCompanyController,
              );

              if (isTwoColumn) {
                return Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: educationField),
                        AppSpacing.w20,
                        Expanded(child: interviewTypeField),
                      ],
                    ),
                    AppSpacing.h20,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: targetRoleField),
                        AppSpacing.w20,
                        Expanded(child: targetCompanyField),
                      ],
                    ),
                  ],
                );
              } else {
                return Column(
                  children: [
                    educationField,
                    AppSpacing.h16,
                    interviewTypeField,
                    AppSpacing.h16,
                    targetRoleField,
                    AppSpacing.h16,
                    targetCompanyField,
                  ],
                );
              }
            },
          ),

          AppSpacing.h24,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // Soft Skills Chips
          Obx(
            () => FilterChipGroup(
              label: 'Soft Skills Evaluation Focus',
              options: SessionController.softSkillsOptions,
              selectedOptions: controller.selectedSoftSkills.toSet(),
              onToggle: controller.toggleSoftSkill,
            ),
          ),

          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // Technical Skills Chips
          Obx(
            () => FilterChipGroup(
              label: 'Technical Skills & Stack',
              options: SessionController.technicalSkillsOptions,
              selectedOptions: controller.selectedTechnicalSkills.toSet(),
              onToggle: controller.toggleTechnicalSkill,
            ),
          ),

          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // Difficulty Level
          Obx(
            () => PillSegmentSelector<DifficultyLevel>(
              label: 'Difficulty Level',
              selectedValue: controller.mockDifficulty.value,
              options: DifficultyLevel.values.map((lvl) {
                return PillOption<DifficultyLevel>(
                  value: lvl,
                  label: lvl.label,
                );
              }).toList(),
              onSelected: controller.setMockDifficulty,
            ),
          ),

          AppSpacing.h24,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // Bottom Action Bar (Merged into Card)
          SessionBottomBar(
            onStart: controller.startPractice,
            isEmbedded: true,
          ),
        ],
      ),
    );
  }
}
