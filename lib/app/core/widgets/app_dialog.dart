import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../constants/app_spacing.dart';
import '../typography/app_typography.dart';

/// Standard desktop dialog shell: width 400–560, padding 24, radius 16,
/// soft shadow, primary action on the right.
class AppDialog extends StatelessWidget {
  final String title;
  final Widget? titleLeading;
  final Widget content;
  final List<Widget>? actions;
  final double maxWidth;

  const AppDialog({
    super.key,
    required this.title,
    this.titleLeading,
    required this.content,
    this.actions,
    this.maxWidth = 440,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final clampedWidth = maxWidth.clamp(400.0, 560.0);

    return Dialog(
      backgroundColor: AppColors.surface(context),
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.5 : 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusDialog),
        side: BorderSide(color: AppColors.border(context), width: 1),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: clampedWidth),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (titleLeading != null) ...[
                    titleLeading!,
                    AppSpacing.w12,
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: AppTypography.sectionTitle.copyWith(
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ),
                ],
              ),
              AppSpacing.h12,
              DefaultTextStyle.merge(
                style: AppTypography.body.copyWith(
                  color: AppColors.textSecondary(context),
                ),
                child: content,
              ),
              if (actions != null && actions!.isNotEmpty) ...[
                AppSpacing.h24,
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: actions!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
