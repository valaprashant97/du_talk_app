import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/onboarding_controller.dart';

class Step4SetupComplete extends GetView<OnboardingController> {
  const Step4SetupComplete({super.key});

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
                constraints: const BoxConstraints(maxWidth: 880),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Celebration Icon & Personalized Greeting
                    Center(
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.green.withValues(alpha: isDark ? 0.2 : 0.1),
                              border: Border.all(
                                color: Colors.green.withValues(alpha: 0.35),
                                width: 2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.check_circle_rounded,
                              color: Colors.green,
                              size: 36,
                            ),
                          ),
                          AppSpacing.h16,
                          Text(
                            controller.fullNameController.text.trim().isNotEmpty
                                ? 'Welcome aboard, ${controller.fullNameController.text.trim()}!'
                                : 'Setup Complete!',
                            textAlign: TextAlign.center,
                            style: AppTypography.brandTitle.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: primaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Your student profile and intelligence preferences are ready. Review your summary below before beginning your practice.',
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

                    // Comprehensive Summary Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : AppColors.lightCard,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          width: 1,
                        ),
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
                          // Academic Profile Summary Section
                          Row(
                            children: [
                              Icon(
                                Icons.badge_outlined,
                                size: 18,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.primary,
                              ),
                              AppSpacing.w8,
                              Text(
                                'Student Information',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: primaryTextColor,
                                ),
                              ),
                            ],
                          ),
                          AppSpacing.h12,
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                          AppSpacing.h12,

                          Builder(
                            builder: (_) {
                              final name = controller.fullNameController.text.trim();
                              final email = controller.emailController.text.trim();
                              final phone = controller.phoneController.text.trim();
                              final programme = controller.programmeController.text.trim();
                              final semester = controller.semesterController.text.trim();
                              final batch = controller.batchController.text.trim();
                              final rollNo = controller.rollNoController.text.trim();
                              final enNo = controller.enrollmentNoController.text.trim();

                              return Column(
                                children: [
                                  _buildSummaryRow('Full Name', name, isDark),
                                  _buildSummaryRow('Programme / Course', programme, isDark),
                                  _buildSummaryRow(
                                      'Semester & Batch', 'Sem $semester • $batch', isDark),
                                  _buildSummaryRow(
                                      'Enrollment Number', enNo.isNotEmpty ? enNo : '-', isDark),
                                  _buildSummaryRow(
                                      'Roll Number', rollNo.isNotEmpty ? rollNo : '-', isDark),
                                  _buildSummaryRow('Email Address', email, isDark),
                                  if (phone.isNotEmpty)
                                    _buildSummaryRow('Phone Number', phone, isDark),
                                ],
                              );
                            },
                          ),

                          AppSpacing.h16,

                          // AI Provider Summary Section
                          Row(
                            children: [
                              Icon(
                                Icons.psychology_outlined,
                                size: 18,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.primary,
                              ),
                              AppSpacing.w8,
                              Text(
                                'AI Intelligence Configuration',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: primaryTextColor,
                                ),
                              ),
                            ],
                          ),
                          AppSpacing.h12,
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                          AppSpacing.h12,

                          Obx(() {
                            final skipped = controller.isAiSkipped.value;
                            final provider = controller.selectedAiProvider.value;
                            final model = controller.selectedModel.value;

                            if (skipped) {
                              return _buildSummaryRow(
                                'Status',
                                'Not configured yet (Configure anytime in Settings)',
                                isDark,
                                valueColor: AppColors.warning,
                              );
                            }

                            return Column(
                              children: [
                                _buildSummaryRow(
                                    'Selected Provider', provider.label, isDark),
                                _buildSummaryRow(
                                  'Selected Model',
                                  model != null && model.isNotEmpty
                                      ? model
                                      : 'Default model',
                                  isDark,
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                    ),

                    AppSpacing.h24,

                    // Start Practicing Action Button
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
                          onPressed: () => controller.finishOnboarding(),
                          icon: const Icon(Icons.rocket_launch_rounded, size: 16),
                          label: const Text('Start Practicing'),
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
                                const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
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

  Widget _buildSummaryRow(
    String label,
    String value,
    bool isDark, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: valueColor ??
                    (isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
