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
                          const SizedBox(height: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Text(
                              'Your student profile and intelligence preferences are ready. You are now all set to begin practicing spoken English and mock interviews.',
                              textAlign: TextAlign.center,
                              style: AppTypography.cardSubtitle.copyWith(
                                fontSize: 13,
                                color: secondaryTextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    AppSpacing.h32,

                    // Start Practicing Action Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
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
                        AppSpacing.w16,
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
                                const EdgeInsets.symmetric(horizontal: 32, vertical: 13),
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
}
