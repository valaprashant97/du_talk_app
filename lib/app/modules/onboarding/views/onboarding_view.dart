import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/onboarding_controller.dart';
import '../widgets/onboarding_progress_bar.dart';
import '../widgets/step1_welcome.dart';
import '../widgets/step2_personal_info.dart';
import '../widgets/step3_ai_provider.dart';
import '../widgets/step4_setup_complete.dart';

class OnboardingView extends GetView<OnboardingController> {
  const OnboardingView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final scaffoldBg =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter): () {
          // If on Step 2 and user presses enter while not submitting, advance
          controller.goToNextStep();
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: scaffoldBg,
          body: SafeArea(
            child: Column(
              children: [
                // Integrated Desktop Top App Bar with Header-Embedded Progress Stepper
                Container(
                  height: 60,
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  decoration: BoxDecoration(
                    color: cardBg,
                    border: Border(
                      bottom: BorderSide(color: borderColor, width: 1),
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, headerConstraints) {
                      final showBadge = headerConstraints.maxWidth >= 760;
                      final maxStepperWidth =
                          (headerConstraints.maxWidth - 440).clamp(160.0, 620.0);

                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          // Left: Logo & Branding
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  'assets/app_logo/logo.png',
                                  width: 28,
                                  height: 28,
                                  fit: BoxFit.contain,
                                ),
                                AppSpacing.w12,
                                Text(
                                  AppConstants.appName,
                                  style: AppTypography.brandTitle.copyWith(
                                    fontSize: 17,
                                    color: primaryTextColor,
                                  ),
                                ),
                                if (showBadge) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.darkActiveItemBg
                                          : AppColors.lightActiveItemBg,
                                      borderRadius:
                                          BorderRadius.circular(AppSpacing.radiusXs),
                                    ),
                                    child: Text(
                                      'Setup Wizard',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.lightTextSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // True Geometric Center: Embedded Wizard Progress Stepper
                          Align(
                            alignment: Alignment.center,
                            child: ConstrainedBox(
                              constraints:
                                  BoxConstraints(maxWidth: maxStepperWidth),
                              child: const OnboardingProgressBar(),
                            ),
                          ),

                          // Right: Theme Mode Quick Toggle
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              icon: Icon(
                                isDark
                                    ? Icons.light_mode_rounded
                                    : Icons.dark_mode_rounded,
                                size: 19,
                                color: isDark
                                    ? AppColors.warning
                                    : AppColors.lightTextSecondary,
                              ),
                              tooltip: isDark
                                  ? 'Switch to Light Mode'
                                  : 'Switch to Dark Mode',
                              onPressed: () {
                                Get.changeThemeMode(
                                  isDark ? ThemeMode.light : ThemeMode.dark,
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // Full-screen Wizard Step Pages (occupying 100% of remaining window space)
                Expanded(
                  child: PageView(
                    controller: controller.pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: const [
                      Step1Welcome(),
                      Step2PersonalInfo(),
                      Step3AiProvider(),
                      Step4SetupComplete(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
