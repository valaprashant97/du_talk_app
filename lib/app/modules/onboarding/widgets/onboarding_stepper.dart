import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';

class OnboardingStepper extends StatelessWidget {
  final int currentStep;

  const OnboardingStepper({
    super.key,
    required this.currentStep,
  });

  static const List<String> _labels = [
    'Student Profile',
    'AI Provider',
    'Voice Recognition',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final successColor = AppColors.successFor(isDark);
    final borderColor = AppColors.border(context);
    final textPrimary = AppColors.textPrimary(context);
    final textMuted = AppColors.textMuted(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: List.generate(_labels.length * 2 - 1, (index) {
                if (index.isOdd) {
                  final stepBefore = index ~/ 2;
                  final isCompletedLine = currentStep > stepBefore;
                  return Expanded(
                    child: Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: isCompletedLine ? successColor : borderColor,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                      ),
                    ),
                  );
                }

                final stepIndex = index ~/ 2;
                final isCompleted = currentStep > stepIndex;
                final isActive = currentStep == stepIndex;

                final Color circleBg;
                final Color circleBorder;
                final Widget circleChild;

                if (isCompleted) {
                  circleBg = successColor;
                  circleBorder = successColor;
                  circleChild = const Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: Colors.white,
                  );
                } else if (isActive) {
                  circleBg = accent;
                  circleBorder = accent;
                  circleChild = Text(
                    '${stepIndex + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.darkBackground : Colors.white,
                    ),
                  );
                } else {
                  circleBg = Colors.transparent;
                  circleBorder = borderColor;
                  circleChild = Text(
                    '${stepIndex + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textMuted,
                    ),
                  );
                }

                final stepCircle = AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: circleBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: circleBorder, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: circleChild,
                );

                if (compact) {
                  return Tooltip(
                    message: _labels[stepIndex],
                    child: stepCircle,
                  );
                }

                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    stepCircle,
                    const SizedBox(width: 8),
                    Text(
                      _labels[stepIndex],
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isActive
                            ? FontWeight.w700
                            : (isCompleted
                                ? FontWeight.w600
                                : FontWeight.w500),
                        color: isActive || isCompleted
                            ? textPrimary
                            : textMuted,
                      ),
                    ),
                  ],
                );
              }),
            ),
            if (compact) ...[
              const SizedBox(height: 10),
              Text(
                'Step ${currentStep + 1} of ${_labels.length}: ${_labels[currentStep]}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
