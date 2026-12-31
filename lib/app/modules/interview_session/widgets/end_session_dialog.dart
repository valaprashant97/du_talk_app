import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../services/tts_service.dart';

Future<void> showEndSessionConfirmationDialog({
  required BuildContext context,
  required VoidCallback onEndSession,
  required VoidCallback onCancelSession,
  VoidCallback? onContinuePractice,
  bool canEndSession = true,
  int userMessageCount = 0,
  int minUserMessages = 10,
  String title = 'End Session?',
  String? message,
}) {
  if (Get.isRegistered<TtsService>()) {
    TtsService.to.stop();
  }
  final isDark = AppColors.isDark(context);
  final resolvedMessage = message ??
      (canEndSession
          ? 'Are you sure you want to end this session?\nYour progress will be saved.'
          : 'You need to send at least $minUserMessages messages before ending the session and generating feedback ($userMessageCount/$minUserMessages sent).\nYou can continue practicing or cancel this session.');

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusDialog),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      titlePadding: const EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        AppSpacing.xxl,
        AppSpacing.xxl,
        AppSpacing.md,
      ),
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        0,
        AppSpacing.xxl,
        AppSpacing.xxl,
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.error,
              size: 20,
            ),
          ),
          AppSpacing.w12,
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Text(
          resolvedMessage,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        0,
        AppSpacing.xxl,
        AppSpacing.xxl,
      ),
      actionsOverflowButtonSpacing: AppSpacing.sm,
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            onContinuePractice?.call();
          },
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
          child: Text(
            'Continue Practice',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
        OutlinedButton(
          onPressed: () {
            if (Get.isRegistered<TtsService>()) {
              TtsService.to.stop();
            }
            Navigator.of(ctx).pop();
            onCancelSession();
          },
          style: OutlinedButton.styleFrom(
            foregroundColor:
                isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            side: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1.1,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
          child: const Text(
            'Cancel Session',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        ElevatedButton(
          onPressed: canEndSession
              ? () {
                  if (Get.isRegistered<TtsService>()) {
                    TtsService.to.stop();
                  }
                  Navigator.of(ctx).pop();
                  onEndSession();
                }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            disabledBackgroundColor:
                isDark ? AppColors.darkActiveItemBg : AppColors.lightBorder,
            disabledForegroundColor:
                isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
          child: const Text(
            'End Session',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
