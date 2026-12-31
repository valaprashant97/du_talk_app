import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../constants/app_spacing.dart';
import '../typography/app_typography.dart';

/// Standard empty / zero-data state with icon, title, short message,
/// and optional action button.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 36,
                color: AppColors.textMuted(context),
              ),
              AppSpacing.h12,
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTypography.cardTitle.copyWith(
                  color: AppColors.textPrimary(context),
                ),
              ),
              if (message != null && message!.isNotEmpty) ...[
                AppSpacing.h4,
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: AppTypography.secondary.copyWith(
                    color: AppColors.textSecondary(context),
                  ),
                ),
              ],
              if (action != null) ...[
                AppSpacing.h16,
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
