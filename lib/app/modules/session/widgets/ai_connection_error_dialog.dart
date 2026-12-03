import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../services/ai_service.dart' show AiVerificationFailureReason;

Future<void> showAiConnectionErrorDialog({
  required BuildContext context,
  required String providerName,
  required String errorMessage,
  String? suggestion,
  AiVerificationFailureReason failureReason = AiVerificationFailureReason.unknown,
  IconData? iconOverride,
  required VoidCallback onOpenSettings,
  VoidCallback? onCancel,
}) {
  final isDark = AppColors.isDark(context);
  final iconData = iconOverride ?? failureReason.icon;

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              iconData,
              color: AppColors.error,
              size: 20,
            ),
          ),
          AppSpacing.w12,
          Expanded(
            child: Text(
              errorMessage,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                height: 1.35,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: (suggestion != null && suggestion.isNotEmpty)
            ? Text(
                suggestion,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              )
            : const SizedBox.shrink(),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            onCancel?.call();
          },
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
          child: Text(
            'Cancel',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            onOpenSettings();
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
          child: const Text(
            'Open Settings',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
