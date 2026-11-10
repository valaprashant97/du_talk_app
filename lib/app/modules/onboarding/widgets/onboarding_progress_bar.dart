import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../controllers/onboarding_controller.dart';

class OnboardingProgressBar extends GetView<OnboardingController> {
  const OnboardingProgressBar({super.key});

  static const List<String> _stepLabels = [
    'Welcome',
    'Personal Info',
    'AI Setup',
    'Complete',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final activeColor =
        isDark ? AppColors.darkBorderSelected : AppColors.primary;
    final completedColor =
        isDark ? AppColors.darkTextPrimary : AppColors.primary;
    final inactiveBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final inactiveBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final inactiveText =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final activeText =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Obx(() {
      final current = controller.currentStep.value;

      return LayoutBuilder(
        builder: (context, constraints) {
          final showLabels = constraints.maxWidth >= 620;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                for (int i = 0; i < _stepLabels.length; i++) ...[
                  // Step indicator item (circle + optional label)
                  _buildStepBadge(
                    stepIndex: i,
                    current: current,
                    isDark: isDark,
                    activeColor: activeColor,
                    completedColor: completedColor,
                    inactiveBorder: inactiveBorder,
                    inactiveBg: inactiveBg,
                    inactiveText: inactiveText,
                    activeText: activeText,
                    showLabel: showLabels,
                  ),

                  // Connector line between steps
                  if (i < _stepLabels.length - 1)
                    Expanded(
                      child: Container(
                        height: 2,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: i < current ? activeColor : inactiveBorder,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      );
    });
  }

  Widget _buildStepBadge({
    required int stepIndex,
    required int current,
    required bool isDark,
    required Color activeColor,
    required Color completedColor,
    required Color inactiveBorder,
    required Color inactiveBg,
    required Color inactiveText,
    required Color activeText,
    required bool showLabel,
  }) {
    final isCompleted = stepIndex < current;
    final isActive = stepIndex == current;

    final badgeBg = isCompleted
        ? completedColor
        : (isActive ? activeColor : inactiveBg);
    final badgeBorder = isCompleted || isActive
        ? (isDark ? AppColors.darkBorderSelected : AppColors.primary)
        : inactiveBorder;
    final badgeContentColor =
        isCompleted || isActive ? Colors.white : inactiveText;

    final badge = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: badgeBg,
        border: Border.all(color: badgeBorder, width: 1.5),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: (isDark ? Colors.black : AppColors.primary)
                      .withValues(alpha: isDark ? 0.35 : 0.15),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                )
              ]
            : null,
      ),
      alignment: Alignment.center,
      child: isCompleted
          ? const Icon(
              Icons.check_rounded,
              size: 14,
              color: Colors.white,
            )
          : Text(
              '${stepIndex + 1}',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: badgeContentColor,
              ),
            ),
    );

    if (!showLabel) {
      return badge;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        const SizedBox(width: 6),
        Text(
          _stepLabels[stepIndex],
          style: TextStyle(
            fontSize: 12,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive ? activeText : inactiveText,
            letterSpacing: -0.1,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
