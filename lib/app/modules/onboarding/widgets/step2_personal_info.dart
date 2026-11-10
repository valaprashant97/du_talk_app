import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/onboarding_controller.dart';

class Step2PersonalInfo extends GetView<OnboardingController> {
  const Step2PersonalInfo({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight > 56 ? constraints.maxHeight - 56 : 0,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header & Live Avatar Preview
                    Center(
                      child: Column(
                        children: [
                          // Live Avatar with Initials
                          Obx(() {
                            final initials = controller.avatarInitials.value;
                            final avatarBg = isDark
                                ? AppColors.darkActiveItemBg
                                : AppColors.primaryDark;

                            return Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: avatarBg,
                                border: Border.all(
                                  color: isDark
                                      ? AppColors.darkBorderSelected
                                      : AppColors.primary,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black
                                        .withValues(alpha: isDark ? 0.35 : 0.1),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                initials,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            );
                          }),
                          AppSpacing.h12,
                          Text(
                            'Student Academic Profile',
                            style: AppTypography.brandTitle.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: primaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Please fill in your academic details. You can update these anytime in your Profile.',
                            textAlign: TextAlign.center,
                            style: AppTypography.cardSubtitle.copyWith(
                              fontSize: 12.5,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),

                    AppSpacing.h24,

                    // Form Fields
                    // 1. Full Name
                    Obx(() => _buildLabeledInput(
                          context,
                          label: 'Full Name *',
                          hint: 'e.g. John Doe',
                          controller: controller.fullNameController,
                          focusNode: controller.fullNameFocus,
                          errorText: controller.fullNameError.value,
                          prefixIcon: Icons.person_outline_rounded,
                          textInputAction: TextInputAction.next,
                          onSubmitted: (_) => controller.emailFocus.requestFocus(),
                        )),

                    AppSpacing.h16,

                    // 2. Email Address & 3. Phone Number
                    LayoutBuilder(
                      builder: (context, fieldConstraints) {
                        final isNarrow = fieldConstraints.maxWidth < 560;

                        final emailField = Obx(() => _buildLabeledInput(
                              context,
                              label: 'Email Address *',
                              hint: 'student@example.com',
                              controller: controller.emailController,
                              focusNode: controller.emailFocus,
                              errorText: controller.emailError.value,
                              prefixIcon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) => controller.phoneFocus.requestFocus(),
                            ));

                        final phoneField = Obx(() => _buildLabeledInput(
                              context,
                              label: 'Phone Number (Optional)',
                              hint: '+1 234 567 8900',
                              controller: controller.phoneController,
                              focusNode: controller.phoneFocus,
                              errorText: controller.phoneError.value,
                              prefixIcon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) =>
                                  controller.programmeFocus.requestFocus(),
                            ));

                        if (isNarrow) {
                          return Column(
                            children: [
                              emailField,
                              AppSpacing.h16,
                              phoneField,
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: emailField),
                            AppSpacing.w16,
                            Expanded(child: phoneField),
                          ],
                        );
                      },
                    ),

                    AppSpacing.h16,

                    // 4. Programme / Course & 5. Semester
                    LayoutBuilder(
                      builder: (context, fieldConstraints) {
                        final isNarrow = fieldConstraints.maxWidth < 560;

                        final programmeField = Obx(() => _buildLabeledInput(
                              context,
                              label: 'Programme / Course *',
                              hint: 'e.g. B.Tech Computer Engineering',
                              controller: controller.programmeController,
                              focusNode: controller.programmeFocus,
                              errorText: controller.programmeError.value,
                              prefixIcon: Icons.school_outlined,
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) => controller.semesterFocus.requestFocus(),
                            ));

                        final semesterField = Obx(() => _buildLabeledInput(
                              context,
                              label: 'Semester *',
                              hint: 'e.g. 6',
                              controller: controller.semesterController,
                              focusNode: controller.semesterFocus,
                              errorText: controller.semesterError.value,
                              prefixIcon: Icons.auto_stories_outlined,
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) => controller.batchFocus.requestFocus(),
                            ));

                        if (isNarrow) {
                          return Column(
                            children: [
                              programmeField,
                              AppSpacing.h16,
                              semesterField,
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: programmeField),
                            AppSpacing.w16,
                            Expanded(flex: 2, child: semesterField),
                          ],
                        );
                      },
                    ),

                    AppSpacing.h16,

                    // 6. Batch & 7. Roll Number
                    LayoutBuilder(
                      builder: (context, fieldConstraints) {
                        final isNarrow = fieldConstraints.maxWidth < 560;

                        final batchField = Obx(() => _buildLabeledInput(
                              context,
                              label: 'Batch *',
                              hint: 'e.g. 2022-2026',
                              controller: controller.batchController,
                              focusNode: controller.batchFocus,
                              errorText: controller.batchError.value,
                              prefixIcon: Icons.group_work_outlined,
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) => controller.rollNoFocus.requestFocus(),
                            ));

                        final rollNoField = Obx(() => _buildLabeledInput(
                              context,
                              label: 'Roll Number *',
                              hint: 'e.g. 42',
                              controller: controller.rollNoController,
                              focusNode: controller.rollNoFocus,
                              errorText: controller.rollNoError.value,
                              prefixIcon: Icons.format_list_numbered_rounded,
                              textInputAction: TextInputAction.next,
                              onSubmitted: (_) =>
                                  controller.enrollmentNoFocus.requestFocus(),
                            ));

                        if (isNarrow) {
                          return Column(
                            children: [
                              batchField,
                              AppSpacing.h16,
                              rollNoField,
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: batchField),
                            AppSpacing.w16,
                            Expanded(child: rollNoField),
                          ],
                        );
                      },
                    ),

                    AppSpacing.h16,

                    // 8. Enrollment Number
                    Obx(() => _buildLabeledInput(
                          context,
                          label: 'Enrollment Number *',
                          hint: 'e.g. 24010101001',
                          controller: controller.enrollmentNoController,
                          focusNode: controller.enrollmentNoFocus,
                          errorText: controller.enrollmentNoError.value,
                          prefixIcon: Icons.badge_outlined,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => controller.goToNextStep(),
                        )),

                    AppSpacing.h24,

                    // Bottom Step Actions
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => controller.goToPreviousStep(),
                          icon: const Icon(Icons.arrow_back_rounded, size: 16),
                          label: const Text('Back'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: secondaryTextColor,
                            side: BorderSide(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                            ),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => controller.goToNextStep(),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                          label: const Text('Continue to AI Setup'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                isDark ? AppColors.darkActiveItemBg : AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            side: BorderSide(
                              color: isDark
                                  ? AppColors.darkBorderSelected
                                  : AppColors.primary,
                            ),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLabeledInput(
    BuildContext context, {
    required String label,
    required String hint,
    required TextEditingController controller,
    required FocusNode focusNode,
    String? errorText,
    required IconData prefixIcon,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    ValueChanged<String>? onSubmitted,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fillBg = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final labelColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          style: TextStyle(fontSize: 13.5, color: textColor),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: 13,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
            prefixIcon: Icon(prefixIcon, size: 18, color: labelColor),
            filled: true,
            fillColor: fillBg,
            errorText: errorText,
            errorMaxLines: 2,
            errorStyle: const TextStyle(
              fontSize: 11,
              color: AppColors.error,
              fontWeight: FontWeight.w500,
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              borderSide: BorderSide(
                color: errorText != null ? AppColors.error : borderColor,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              borderSide: BorderSide(
                color: errorText != null
                    ? AppColors.error
                    : (isDark
                        ? AppColors.darkBorderSelected
                        : AppColors.primary),
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
