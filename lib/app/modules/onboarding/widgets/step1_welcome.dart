import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/onboarding_controller.dart';

class Step1Welcome extends GetView<OnboardingController> {
  const Step1Welcome({super.key});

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
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Logo & App Name Header
                    Container(
                      width: 72,
                      height: 72,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : AppColors.lightCard,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/app_logo/logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    AppSpacing.h16,
                    Text(
                      'Welcome to ${AppConstants.appName}',
                      textAlign: TextAlign.center,
                      style: AppTypography.brandTitle.copyWith(
                        fontSize: 26,
                        color: primaryTextColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580),
                      child: Text(
                        'Your dedicated AI language companion designed to elevate your English fluency, behavioral articulation, and technical interview confidence.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyRegular.copyWith(
                          color: secondaryTextColor,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    AppSpacing.h24,

                    // Feature Grid / Cards (2x2)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 840),
                      child: LayoutBuilder(
                        builder: (context, cardConstraints) {
                          final isNarrow = cardConstraints.maxWidth < 560;

                          final cards = [
                            _FeatureCard(
                              icon: Icons.record_voice_over_rounded,
                              title: 'English Speaking Practice',
                              description:
                                  'Engage in spontaneous, interactive spoken dialogues on everyday topics with real-time speech synthesis.',
                              isDark: isDark,
                            ),
                            _FeatureCard(
                              icon: Icons.psychology_rounded,
                              title: 'AI Conversations',
                              description:
                                  'Experience intelligent multi-turn conversations powered by local Ollama models or OpenRouter cloud LLMs.',
                              isDark: isDark,
                            ),
                            _FeatureCard(
                              icon: Icons.work_outline_rounded,
                              title: 'Mock Interviews',
                              description:
                                  'Simulate realistic technical and HR behavioral interview rounds with targeted follow-up inquiries.',
                              isDark: isDark,
                            ),
                            _FeatureCard(
                              icon: Icons.insights_rounded,
                              title: 'Personalized Feedback',
                              description:
                                  'Receive automated evaluations, pronunciation assessment, vocabulary tips, and pacing analytics.',
                              isDark: isDark,
                            ),
                          ];

                          if (isNarrow) {
                            return Column(
                              children: cards
                                  .map((c) => Padding(
                                        padding: const EdgeInsets.only(bottom: 12),
                                        child: c,
                                      ))
                                  .toList(),
                            );
                          }

                          return Column(
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: cards[0]),
                                  AppSpacing.w16,
                                  Expanded(child: cards[1]),
                                ],
                              ),
                              AppSpacing.h16,
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: cards[2]),
                                  AppSpacing.w16,
                                  Expanded(child: cards[3]),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),

                    AppSpacing.h32,

                    // Get Started Button
                    ElevatedButton(
                      onPressed: () => controller.goToNextStep(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            isDark ? AppColors.darkActiveItemBg : AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                          side: BorderSide(
                            color: isDark ? AppColors.darkBorderSelected : AppColors.primary,
                            width: 1,
                          ),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Get Started',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.1,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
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

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool isDark;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final titleColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final descColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final iconColor =
        isDark ? AppColors.darkTextPrimary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: (isDark ? AppColors.darkActiveItemBg : AppColors.primary)
                  .withValues(alpha: isDark ? 0.5 : 0.08),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(
                color: borderColor,
                width: 1,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: iconColor),
          ),
          AppSpacing.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: descColor,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
