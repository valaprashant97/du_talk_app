import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../services/whisper_stt_service.dart';
import '../controllers/onboarding_controller.dart';

class OnboardingVoiceStep extends GetView<OnboardingController> {
  const OnboardingVoiceStep({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final borderColor = AppColors.border(context);
    final primaryText = AppColors.textPrimary(context);
    final secondaryText = AppColors.textSecondary(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header with segmented quality tabs (matches AI Provider step & Settings)
        LayoutBuilder(
          builder: (context, constraints) {
            final stackHeader = constraints.maxWidth < 520;
            final titleBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Voice Recognition',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose voice recognition quality and download the model to finish.',
                  style: TextStyle(
                    fontSize: 13,
                    color: secondaryText,
                  ),
                ),
              ],
            );

            final tabs = Obx(() {
              final current = controller.selectedWhisperModel.value;
              final isBusy = controller.isWhisperModelLoading.value ||
                  controller.isWhisperModelDownloading.value;
              return _buildQualityTabs(context, isDark, current, isBusy);
            });

            if (stackHeader) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleBlock,
                  AppSpacing.h12,
                  tabs,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: titleBlock),
                AppSpacing.w16,
                tabs,
              ],
            );
          },
        ),
        AppSpacing.h20,
        Divider(height: 1, thickness: 1, color: borderColor),
        AppSpacing.h20,

        // Selected model full-width status & download bar (matches Settings WhisperSttSection)
        Obx(() {
          final model = controller.selectedWhisperModel.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildStatusBar(
                context: context,
                isDark: isDark,
                model: model,
                isReady: controller.isWhisperModelReady.value,
                isLoading: controller.isWhisperModelLoading.value,
                isDownloading: controller.isWhisperModelDownloading.value,
                progress: controller.whisperDownloadProgress.value,
                statusMessage: controller.whisperStatusMessage.value,
                error: controller.whisperErrorMessage.value,
              ),
              const SizedBox(height: 10),
              Text(
                '${model.description} (${model.sizeLabel}).',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textMuted(context),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildQualityTabs(
    BuildContext context,
    bool isDark,
    WhisperSttModel currentModel,
    bool isBusy,
  ) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final containerBg = isDark ? AppColors.darkCard : AppColors.lightCard;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: borderColor),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: WhisperSttModel.values.map((model) {
            final isSelected = currentModel == model;
            final isDisabled = isBusy && !isSelected;
            final selectedBg = isDark
                ? AppColors.darkActiveItemBg
                : AppColors.lightActiveItemBg;

            return Tooltip(
              message: '${model.label} • ${model.sizeLabel}',
              waitDuration: const Duration(milliseconds: 300),
              child: GestureDetector(
                key: Key('onboarding_voice_${model.quality.name}'),
                onTap: isDisabled
                    ? null
                    : () => controller.selectWhisperModel(model),
                behavior: HitTestBehavior.opaque,
                child: MouseRegion(
                  cursor: isDisabled
                      ? SystemMouseCursors.basic
                      : SystemMouseCursors.click,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    opacity: isDisabled ? 0.5 : 1.0,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      constraints: const BoxConstraints(minWidth: 78),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? selectedBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                        border: isSelected
                            ? Border.all(
                                color: isDark
                                    ? AppColors.darkBorderSelected
                                        .withValues(alpha: 0.45)
                                    : AppColors.lightBorderSelected
                                        .withValues(alpha: 0.3),
                              )
                            : Border.all(color: Colors.transparent),
                      ),
                      child: Text(
                        model.qualityLabel,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? AppColors.textPrimary(context)
                              : AppColors.textSecondary(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildStatusBar({
    required BuildContext context,
    required bool isDark,
    required WhisperSttModel model,
    required bool isReady,
    required bool isLoading,
    required bool isDownloading,
    required double progress,
    required String statusMessage,
    required String? error,
  }) {
    final surfaceColor = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.65)
        : AppColors.lightCard;
    final borderColor = isDark
        ? AppColors.darkBorder.withValues(alpha: 0.55)
        : AppColors.lightBorder;
    final textPrimary = AppColors.textPrimary(context);
    final textSecondary = AppColors.textSecondary(context);

    final readyColor = AppColors.successFor(isDark);
    final warnColor = AppColors.warningFor(isDark);
    final errorColor = AppColors.errorFor(isDark);
    final activeColor = isDark ? AppColors.primaryLight : AppColors.primary;

    final hasError = error != null && error.isNotEmpty;

    final Color iconAccent = isDownloading || isLoading
        ? activeColor
        : (isReady ? readyColor : (hasError ? errorColor : warnColor));

    final String statusLabel;
    if (isDownloading) {
      statusLabel = 'Downloading...';
    } else if (isLoading) {
      statusLabel = 'Loading...';
    } else if (isReady) {
      statusLabel = 'Ready';
    } else if (hasError) {
      statusLabel = 'Download failed';
    } else {
      statusLabel = 'Not available';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: hasError ? errorColor.withValues(alpha: 0.4) : borderColor,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconAccent.withValues(alpha: isDark ? 0.14 : 0.10),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                alignment: Alignment.center,
                child: (isLoading || isDownloading)
                    ? SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: activeColor,
                        ),
                      )
                    : Icon(
                        isReady
                            ? Icons.check_circle_outline_rounded
                            : (hasError
                                ? Icons.error_outline_rounded
                                : Icons.download_for_offline_outlined),
                        size: 18,
                        color: iconAccent,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      model.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.cardTitle.copyWith(
                        fontSize: 13.5,
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '•',
                      style: AppTypography.badgeText.copyWith(
                        color: textSecondary,
                      ),
                    ),
                    Text(
                      statusLabel,
                      style: AppTypography.badgeText.copyWith(
                        fontSize: 12.5,
                        color: isReady
                            ? readyColor
                            : (hasError ? errorColor : textSecondary),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (isDownloading && progress > 0)
                      Text(
                        '${(progress * 100).toInt()}%',
                        style: AppTypography.badgeText.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: activeColor,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (isDownloading)
                OutlinedButton(
                  key: const Key('onboarding_voice_cancel_btn'),
                  onPressed: controller.cancelWhisperDownload,
                  style: OutlinedButton.styleFrom(
                    backgroundColor:
                        isDark ? AppColors.darkCard : AppColors.lightSurface,
                    side: BorderSide(color: borderColor),
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                  child: Text(
                    'Cancel',
                    style: AppTypography.badgeText.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else if (isReady && !isLoading)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: readyColor.withValues(alpha: isDark ? 0.16 : 0.10),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusChip),
                    border: Border.all(
                      color: readyColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_rounded, size: 15, color: readyColor),
                      const SizedBox(width: 4),
                      Text(
                        'Ready',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: readyColor,
                        ),
                      ),
                    ],
                  ),
                )
              else if (!isLoading)
                ElevatedButton.icon(
                  key: const Key('onboarding_voice_download_btn'),
                  onPressed: controller.downloadSelectedWhisperModel,
                  icon: Icon(
                    hasError ? Icons.refresh_rounded : Icons.download_rounded,
                    size: 15,
                  ),
                  label: Text(
                    hasError ? 'Retry' : 'Download',
                    style: AppTypography.badgeText.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark
                        ? AppColors.darkActiveItemBg
                        : AppColors.lightActiveItemBg,
                    foregroundColor: textPrimary,
                    elevation: 0,
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      side: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorderSelected
                                .withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (isDownloading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              child: LinearProgressIndicator(
                value: progress > 0 ? progress : null,
                minHeight: 4,
                backgroundColor: isDark
                    ? AppColors.darkCard
                    : AppColors.lightBorder.withValues(alpha: 0.5),
                valueColor: AlwaysStoppedAnimation<Color>(activeColor),
              ),
            ),
            if (statusMessage.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                statusMessage,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: textSecondary,
                ),
              ),
            ],
          ],
          if (hasError) ...[
            const SizedBox(height: 8),
            Text(
              error,
              style: AppTypography.cardSubtitle.copyWith(
                fontSize: 12,
                color: errorColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
