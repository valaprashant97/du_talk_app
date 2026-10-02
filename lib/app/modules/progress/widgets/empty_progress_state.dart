import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';

class EmptyProgressState extends StatelessWidget {
  final VoidCallback onStartPractice;
  final String title;
  final String message;

  const EmptyProgressState({
    super.key,
    required this.onStartPractice,
    this.title = 'No practice sessions yet',
    this.message =
        'Complete your first English conversation or interview session to see your progress here.',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.xxxl,
      ),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2433) : const Color(0xFFF1F5F9),
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark
                    ? const Color(0xFF282F3E)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Icon(
              Icons.auto_awesome_outlined,
              size: 26,
              color: isDark ? AppColors.primaryLight : AppColors.primary,
            ),
          ),
          AppSpacing.h16,
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: primaryTextColor,
              letterSpacing: -0.2,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: secondaryTextColor,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          AppSpacing.h24,
          ElevatedButton.icon(
            onPressed: onStartPractice,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Start Practice'),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isDark ? const Color(0xFF222736) : AppColors.primary,
              foregroundColor:
                  isDark ? AppColors.darkTextPrimary : Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                side: BorderSide(
                  color: isDark
                      ? const Color(0xFF333B50)
                      : const Color(0xFF384054),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
