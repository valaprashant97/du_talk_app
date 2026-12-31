import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_spacing.dart';
import '../controllers/onboarding_controller.dart';
import '../widgets/onboarding_ai_step.dart';
import '../widgets/onboarding_profile_step.dart';
import '../widgets/onboarding_stepper.dart';
import '../widgets/onboarding_voice_step.dart';

class OnboardingView extends GetView<OnboardingController> {
  const OnboardingView({super.key});

  Widget _buildStepContent(int step) {
    switch (step) {
      case OnboardingController.stepProfile:
        return const OnboardingProfileStep();
      case OnboardingController.stepAiProvider:
        return const OnboardingAiStep();
      case OnboardingController.stepVoiceRecognition:
        return const OnboardingVoiceStep();
      default:
        return const OnboardingProfileStep();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bgColor = AppColors.background(context);
    final surfaceColor = AppColors.surface(context);
    final borderColor = AppColors.border(context);
    final textPrimary = AppColors.textPrimary(context);
    final textSecondary = AppColors.textSecondary(context);

    return PopScope(
      canPop: false,
      child: Scaffold(
        key: const Key('onboarding_view'),
        backgroundColor: bgColor,
        body: SafeArea(
          child: Center(
            child: Obx(() {
              if (controller.isInitializing.value) {
                return const CircularProgressIndicator();
              }

              return LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 600;
                  final horizontalPad = isCompact ? 16.0 : 32.0;
                  final cardPad = isCompact ? 20.0 : 28.0;

                  return SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: isCompact ? 16.0 : 28.0,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Container(
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusDialog),
                          border: Border.all(color: borderColor, width: 1),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.35 : 0.06,
                              ),
                              blurRadius: 28,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Top Brand Header
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                cardPad,
                                cardPad,
                                cardPad,
                                18,
                              ),
                              child: Row(
                                children: [
                                  Image.asset(
                                    'assets/app_logo/logo.png',
                                    width: 36,
                                    height: 36,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => Icon(
                                      Icons.record_voice_over_rounded,
                                      size: 28,
                                      color: AppColors.accent(context),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Welcome to DuTalk',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Complete these 3 quick steps to set up your workspace',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Step Progress Indicator
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                cardPad,
                                0,
                                cardPad,
                                18,
                              ),
                              child: Obx(
                                () => OnboardingStepper(
                                  currentStep: controller.currentStep.value,
                                ),
                              ),
                            ),

                            Divider(height: 1, thickness: 1, color: borderColor),

                            // Active Step Body
                            Padding(
                              padding: EdgeInsets.all(cardPad),
                              child: Obx(() {
                                final step = controller.currentStep.value;
                                return AnimatedSwitcher(
                                  duration: AppDurations.resolve(
                                    context,
                                    AppDurations.page,
                                  ),
                                  child: KeyedSubtree(
                                    key: ValueKey('onboarding_step_$step'),
                                    child: _buildStepContent(step),
                                  ),
                                );
                              }),
                            ),

                            Divider(height: 1, thickness: 1, color: borderColor),

                            // Footer Back / Next / Finish Actions
                            Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: cardPad,
                                vertical: 16,
                              ),
                              child: _buildFooter(context, isDark),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, bool isDark) {
    final borderColor = AppColors.border(context);
    final textPrimary = AppColors.textPrimary(context);
    final textSecondary = AppColors.textSecondary(context);
    final buttonBg = isDark
        ? AppColors.darkActiveItemBg
        : AppColors.lightActiveItemBg;

    return Obx(() {
      final step = controller.currentStep.value;
      final isFirst = step == OnboardingController.stepProfile;
      final isLast = step == OnboardingController.stepVoiceRecognition;

      final bool isBusy = controller.isSavingProfile.value ||
          controller.isTestingConnection.value ||
          controller.isFinishing.value;

      final bool isPrimaryEnabled;
      if (isBusy) {
        isPrimaryEnabled = false;
      } else if (step == OnboardingController.stepAiProvider) {
        isPrimaryEnabled = controller.canGoNextFromAi;
      } else if (isLast) {
        isPrimaryEnabled = controller.canFinish;
      } else {
        isPrimaryEnabled = true;
      }

      final String primaryLabel;
      if (controller.isSavingProfile.value) {
        primaryLabel = 'Saving...';
      } else if (controller.isFinishing.value) {
        primaryLabel = 'Finishing...';
      } else if (isLast) {
        primaryLabel = 'Finish';
      } else {
        primaryLabel = 'Next';
      }

      return Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!isFirst)
            OutlinedButton.icon(
              key: const Key('onboarding_back_btn'),
              onPressed: isBusy ? null : controller.goBack,
              icon: const Icon(Icons.arrow_back_rounded, size: 17),
              label: const Text(
                'Back',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: textSecondary,
                side: BorderSide(color: borderColor, width: 1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
              ),
            )
          else
            Text(
              'Step ${step + 1} of ${OnboardingController.totalSteps}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: textSecondary,
              ),
            ),
          ElevatedButton.icon(
            key: const Key('onboarding_next_btn'),
            onPressed: isPrimaryEnabled ? controller.handleNextOrFinish : null,
            icon: (controller.isSavingProfile.value ||
                    controller.isFinishing.value)
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: textPrimary,
                    ),
                  )
                : Icon(
                    isLast
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                    size: 18,
                  ),
            label: Text(
              primaryLabel,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonBg,
              foregroundColor: textPrimary,
              disabledBackgroundColor: AppColors.disabled(context),
              disabledForegroundColor: AppColors.disabledText(context),
              elevation: 0,
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                side: BorderSide(
                  color: isPrimaryEnabled
                      ? (isDark
                          ? AppColors.darkBorderSelected.withValues(alpha: 0.5)
                          : AppColors.lightBorderSelected
                              .withValues(alpha: 0.35))
                      : borderColor,
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}
