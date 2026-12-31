import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../services/whisper_stt_service.dart';
import 'settings_card.dart';
import 'settings_section_header.dart';

class WhisperSttSection extends GetView<SettingsController> {
  const WhisperSttSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final current = controller.selectedWhisperModel.value;
            final isBusy = controller.isWhisperModelLoading.value ||
                controller.isWhisperModelDownloading.value;

            return SettingsSectionHeader(
              title: 'Voice Recognition',
              subtitle: 'Choose voice recognition quality',
              trailing: _buildQualityTabs(context, isDark, current, isBusy),
            );
          }),
          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,
          Obx(
            () => _ModelStatusBar(
              modelName: controller.selectedWhisperModel.value.label,
              isReady: controller.isWhisperModelReady.value,
              isLoading: controller.isWhisperModelLoading.value,
              isDownloading: controller.isWhisperModelDownloading.value,
              progress: controller.whisperDownloadProgress.value,
              error: controller.whisperErrorMessage.value,
              onDownload: controller.downloadSelectedWhisperModel,
              onDelete: controller.deleteSelectedWhisperModel,
              onCancel: controller.cancelWhisperModelDownload,
              isDark: isDark,
            ),
          ),
        ],
      ),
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
            return _QualityTabItem(
              label: model.qualityLabel,
              tooltip: '${model.label} • ${model.sizeLabel}',
              isSelected: currentModel == model,
              isDark: isDark,
              isDisabled: isBusy,
              onTap: () => controller.setWhisperModel(model),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _QualityTabItem extends StatefulWidget {
  final String label;
  final String tooltip;
  final bool isSelected;
  final bool isDark;
  final bool isDisabled;
  final VoidCallback onTap;

  const _QualityTabItem({
    required this.label,
    required this.tooltip,
    required this.isSelected,
    required this.isDark,
    required this.isDisabled,
    required this.onTap,
  });

  @override
  State<_QualityTabItem> createState() => _QualityTabItemState();
}

class _QualityTabItemState extends State<_QualityTabItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final isSelected = widget.isSelected;

    final selectedBg =
        isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg;
    final hoverBg =
        isDark ? AppColors.darkHover : AppColors.lightHover;

    final selectedTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final idleTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: !widget.isDisabled,
      label: widget.label,
      child: MouseRegion(
        cursor: widget.isDisabled
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.isDisabled ? null : widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Tooltip(
            message: widget.tooltip,
            waitDuration: const Duration(milliseconds: 300),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: widget.isDisabled && !isSelected ? 0.55 : 1.0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minWidth: 84),
                alignment: Alignment.center,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: isSelected
                      ? selectedBg
                      : (_isHovered && !widget.isDisabled
                          ? hoverBg
                          : Colors.transparent),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                  border: isSelected
                      ? Border.all(
                          color: isDark
                              ? AppColors.darkBorderSelected
                                  .withValues(alpha: 0.45)
                              : AppColors.lightBorderSelected
                                  .withValues(alpha: 0.3),
                          width: 1,
                        )
                      : Border.all(color: Colors.transparent, width: 1),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.3 : 0.08),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? selectedTextColor
                        : (_isHovered && !widget.isDisabled
                            ? (isDark
                                ? Colors.white
                                : AppColors.lightTextPrimary)
                            : idleTextColor),
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModelStatusBar extends StatelessWidget {
  final String modelName;
  final bool isReady;
  final bool isLoading;
  final bool isDownloading;
  final double progress;
  final String? error;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback onCancel;
  final bool isDark;

  const _ModelStatusBar({
    required this.modelName,
    required this.isReady,
    required this.isLoading,
    required this.isDownloading,
    required this.progress,
    required this.error,
    required this.onDownload,
    required this.onDelete,
    required this.onCancel,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final surfaceColor = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.65)
        : AppColors.lightCard;
    final borderColor = isDark
        ? AppColors.darkBorder.withValues(alpha: 0.55)
        : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final readyColor = AppColors.successFor(isDark);
    final warnColor = AppColors.warningFor(isDark);
    final activeColor = isDark ? AppColors.primaryLight : AppColors.primary;

    final Color iconAccent = isDownloading || isLoading
        ? activeColor
        : (isReady ? readyColor : warnColor);

    final String statusLabel;
    if (isDownloading) {
      statusLabel = 'Downloading...';
    } else if (isLoading) {
      statusLabel = 'Loading...';
    } else if (isReady) {
      statusLabel = 'Ready';
    } else {
      statusLabel = 'Not available';
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconAccent.withValues(alpha: isDark ? 0.14 : 0.10),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                alignment: Alignment.center,
                child: (isLoading || isDownloading)
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: activeColor,
                        ),
                      )
                    : Icon(
                        isReady
                            ? Icons.check_circle_outline_rounded
                            : Icons.download_for_offline_outlined,
                        size: 17,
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
                      modelName,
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
                        color: textSecondary,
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
                  onPressed: onCancel,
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
                OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 15,
                    color: AppColors.error,
                  ),
                  label: Text(
                    'Delete',
                    style: AppTypography.badgeText.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.error.withValues(
                      alpha: isDark ? 0.08 : 0.05,
                    ),
                    side: BorderSide(
                      color: AppColors.error.withValues(alpha: 0.35),
                    ),
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                )
              else if (!isLoading)
                ElevatedButton.icon(
                  onPressed: onDownload,
                  icon: Icon(
                    Icons.download_rounded,
                    size: 15,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  label: Text(
                    'Download',
                    style: AppTypography.badgeText.copyWith(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark
                        ? AppColors.darkActiveItemBg
                        : AppColors.lightActiveItemBg,
                    foregroundColor: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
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
          ],
          if (error != null && error!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              style: AppTypography.cardSubtitle.copyWith(
                fontSize: 12,
                color: AppColors.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
