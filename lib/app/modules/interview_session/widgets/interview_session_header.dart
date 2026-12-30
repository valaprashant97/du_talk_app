import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../services/tts_service.dart';
import 'end_session_dialog.dart';

class InterviewSessionHeader extends StatelessWidget {
  final VoidCallback? onEndSession;
  final VoidCallback? onCancelSession;
  final String? elapsedTimeText;
  final bool canEndSession;
  final int userMessageCount;
  final int minUserMessages;

  const InterviewSessionHeader({
    super.key,
    this.onEndSession,
    this.onCancelSession,
    this.elapsedTimeText,
    this.canEndSession = true,
    this.userMessageCount = 0,
    this.minUserMessages = 10,
  });

  void _showEndSessionDialog(BuildContext context) {
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    showEndSessionConfirmationDialog(
      context: context,
      canEndSession: canEndSession,
      userMessageCount: userMessageCount,
      minUserMessages: minUserMessages,
      onContinuePractice: () {},
      onCancelSession: () {
        if (Get.isRegistered<TtsService>()) {
          TtsService.to.stop();
        }
        if (onCancelSession != null) {
          onCancelSession!();
        } else if (Get.key.currentState?.canPop() ?? false) {
          Get.back();
        }
      },
      onEndSession: () {
        if (Get.isRegistered<TtsService>()) {
          TtsService.to.stop();
        }
        if (onEndSession != null) {
          onEndSession!();
        } else {
          Get.back();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(
          bottom: BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (elapsedTimeText != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 14,
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  elapsedTimeText!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                    color: isDark ? AppColors.primaryLight : AppColors.primary,
                  ),
                ),
              ],
            )
          else
            const SizedBox.shrink(),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: OutlinedButton.icon(
              onPressed: () => _showEndSessionDialog(context),
              icon: const Icon(
                Icons.stop_circle_outlined,
                size: 16,
                color: AppColors.error,
              ),
              label: const Text(
                'End Session',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.error,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                  color: AppColors.error.withValues(alpha: 0.4),
                  width: 1.2,
                ),
                backgroundColor: AppColors.error.withValues(alpha: 0.04),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
