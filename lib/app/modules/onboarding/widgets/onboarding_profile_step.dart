import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/utils/profile_validator.dart';
import '../controllers/onboarding_controller.dart';

class OnboardingProfileStep extends GetView<OnboardingController> {
  const OnboardingProfileStep({super.key});

  Widget _buildField({
    required Key fieldKey,
    required TextEditingController textController,
    required String label,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    required bool isDark,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required Color borderColor,
    required Color inputFillColor,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    VoidCallback? onFieldSubmitted,
  }) {
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final mutedColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return TextFormField(
      key: fieldKey,
      controller: textController,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      validator: validator,
      onFieldSubmitted:
          onFieldSubmitted != null ? (_) => onFieldSubmitted() : null,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: primaryTextColor,
      ),
      decoration: InputDecoration(
        labelText: '$label *',
        hintText: hint,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: secondaryTextColor,
        ),
        hintStyle: TextStyle(
          fontSize: 13,
          color: mutedColor,
        ),
        prefixIcon: Icon(icon, size: 19, color: accent),
        filled: true,
        fillColor: inputFillColor,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: const BorderSide(color: AppColors.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        errorMaxLines: 2,
      ),
    );
  }

  Widget _buildResponsiveRow({
    required bool stackSingleColumn,
    required Widget first,
    required Widget second,
  }) {
    if (stackSingleColumn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          first,
          const SizedBox(height: 16),
          second,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 16),
        Expanded(child: second),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final borderColor = AppColors.border(context);
    final inputFillColor =
        isDark ? AppColors.darkBackground : AppColors.lightCard;
    final primaryTextColor = AppColors.textPrimary(context);
    final secondaryTextColor = AppColors.textSecondary(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackSingleColumn = constraints.maxWidth < 540;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Student Profile',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: primaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Enter your academic details. All fields are required.',
              style: TextStyle(
                fontSize: 13,
                color: secondaryTextColor,
              ),
            ),
            AppSpacing.h20,
            Obx(
              () => Form(
                key: controller.profileFormKey,
                autovalidateMode: controller.profileAutovalidateMode.value,
                child: Column(
                  children: [
                    // Row 1: First Name | Last Name
                    _buildResponsiveRow(
                      stackSingleColumn: stackSingleColumn,
                      first: _buildField(
                        fieldKey: const Key('onboarding_first_name_field'),
                        textController: controller.firstNameCtrl,
                        label: 'First Name',
                        hint: 'Enter your first name',
                        icon: Icons.person_outline_rounded,
                        validator: ProfileValidator.validateFirstName,
                        isDark: isDark,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        borderColor: borderColor,
                        inputFillColor: inputFillColor,
                      ),
                      second: _buildField(
                        fieldKey: const Key('onboarding_last_name_field'),
                        textController: controller.lastNameCtrl,
                        label: 'Last Name',
                        hint: 'Enter your last name',
                        icon: Icons.person_outline_rounded,
                        validator: ProfileValidator.validateLastName,
                        isDark: isDark,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        borderColor: borderColor,
                        inputFillColor: inputFillColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Row 2: Programme | Semester
                    _buildResponsiveRow(
                      stackSingleColumn: stackSingleColumn,
                      first: _buildField(
                        fieldKey: const Key('onboarding_programme_field'),
                        textController: controller.programmeCtrl,
                        label: 'Programme',
                        hint: 'e.g. B.Tech (CSE)',
                        icon: Icons.school_outlined,
                        validator: ProfileValidator.validateProgramme,
                        isDark: isDark,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        borderColor: borderColor,
                        inputFillColor: inputFillColor,
                      ),
                      second: _buildField(
                        fieldKey: const Key('onboarding_semester_field'),
                        textController: controller.semesterCtrl,
                        label: 'Semester',
                        hint: 'e.g. 6',
                        icon: Icons.auto_stories_outlined,
                        validator: ProfileValidator.validateSemester,
                        isDark: isDark,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        borderColor: borderColor,
                        inputFillColor: inputFillColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Row 3: Batch | Enrollment Number
                    _buildResponsiveRow(
                      stackSingleColumn: stackSingleColumn,
                      first: _buildField(
                        fieldKey: const Key('onboarding_batch_field'),
                        textController: controller.batchCtrl,
                        label: 'Batch',
                        hint: 'e.g. 2022-2026',
                        icon: Icons.group_work_outlined,
                        validator: ProfileValidator.validateBatch,
                        isDark: isDark,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        borderColor: borderColor,
                        inputFillColor: inputFillColor,
                      ),
                      second: _buildField(
                        fieldKey: const Key('onboarding_enrollment_field'),
                        textController: controller.enrollmentCtrl,
                        label: 'Enrollment Number',
                        hint: 'Enter enrollment number',
                        icon: Icons.badge_outlined,
                        validator: ProfileValidator.validateEnrollmentNo,
                        isDark: isDark,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        borderColor: borderColor,
                        inputFillColor: inputFillColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Row 4: Roll Number | Email Address
                    _buildResponsiveRow(
                      stackSingleColumn: stackSingleColumn,
                      first: _buildField(
                        fieldKey: const Key('onboarding_roll_field'),
                        textController: controller.rollCtrl,
                        label: 'Roll Number',
                        hint: 'Enter roll number',
                        icon: Icons.format_list_numbered_rounded,
                        validator: ProfileValidator.validateRollNo,
                        isDark: isDark,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        borderColor: borderColor,
                        inputFillColor: inputFillColor,
                      ),
                      second: _buildField(
                        fieldKey: const Key('onboarding_email_field'),
                        textController: controller.emailCtrl,
                        label: 'Email Address',
                        hint: 'student@university.edu',
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: controller.handleNextOrFinish,
                        validator: ProfileValidator.validateEmail,
                        isDark: isDark,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        borderColor: borderColor,
                        inputFillColor: inputFillColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
