import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';

class VoiceVolumeSliderTile extends StatelessWidget {
  final double volume;
  final bool isMuted;
  final ValueChanged<double> onChanged;
  final VoidCallback onToggleMute;

  const VoiceVolumeSliderTile({
    super.key,
    required this.volume,
    required this.isMuted,
    required this.onChanged,
    required this.onToggleMute,
  });

  IconData _getVolumeIcon() {
    if (isMuted || volume == 0) return Icons.volume_off_rounded;
    if (volume < 0.35) return Icons.volume_mute_rounded;
    if (volume < 0.70) return Icons.volume_down_rounded;
    return Icons.volume_up_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveVolume = isMuted ? 0.0 : volume;
    final percentText = '${(effectiveVolume * 100).round()}%';

    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: onToggleMute,
                  icon: Icon(
                    _getVolumeIcon(),
                    size: 20,
                    color: isMuted
                        ? AppColors.error
                        : (isDark
                            ? AppColors.primaryLight
                            : AppColors.primary),
                  ),
                  tooltip: isMuted ? 'Unmute' : 'Mute',
                  splashRadius: 18,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                ),
                AppSpacing.w8,
                Text(
                  'Voice Volume',
                  style: AppTypography.settingLabel.copyWith(
                    color: textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightCard,
                borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
              ),
              child: Text(
                percentText,
                style: AppTypography.badgeText.copyWith(
                  color: isMuted
                      ? AppColors.error
                      : (isDark
                          ? AppColors.primaryLight
                          : AppColors.primaryDark),
                ),
              ),
            ),
          ],
        ),
        AppSpacing.h8,
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor:
                isDark ? AppColors.primaryLight : AppColors.primary,
            inactiveTrackColor:
                isDark ? AppColors.darkBorder : AppColors.lightBorder,
            thumbColor: isDark ? AppColors.primaryLight : AppColors.primary,
            overlayColor: (isDark ? AppColors.primaryLight : AppColors.primary)
                .withValues(alpha: 0.15),
            trackHeight: 5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          ),
          child: Slider(
            value: effectiveVolume,
            min: 0.0,
            max: 1.0,
            onChanged: onChanged,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '0% (Mute)',
                style: AppTypography.cardSubtitle.copyWith(
                  color: textSecondary,
                  fontSize: 11,
                ),
              ),
              Text(
                '50%',
                style: AppTypography.cardSubtitle.copyWith(
                  color: textSecondary,
                  fontSize: 11,
                ),
              ),
              Text(
                '100% (Max)',
                style: AppTypography.cardSubtitle.copyWith(
                  color: textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SpeechSpeedSliderTile extends StatelessWidget {
  final double speed;
  final ValueChanged<double> onChanged;

  const SpeechSpeedSliderTile({
    super.key,
    required this.speed,
    required this.onChanged,
  });

  String _getSpeedLabel(double val) {
    if (val <= 0.75) return '${val.toStringAsFixed(2)}x (Slow)';
    if (val == 1.0) return '1.00x (Normal)';
    if (val <= 1.25) return '${val.toStringAsFixed(2)}x (Brisk)';
    return '${val.toStringAsFixed(2)}x (Fast)';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final presets = [0.75, 1.0, 1.25, 1.5];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  Icons.speed_rounded,
                  size: 20,
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                ),
                AppSpacing.w12,
                Text(
                  'Speech Speed',
                  style: AppTypography.settingLabel.copyWith(
                    color: textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightCard,
                borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
              ),
              child: Text(
                _getSpeedLabel(speed),
                style: AppTypography.badgeText.copyWith(
                  color:
                      isDark ? AppColors.primaryLight : AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
        AppSpacing.h8,
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor:
                isDark ? AppColors.primaryLight : AppColors.primary,
            inactiveTrackColor:
                isDark ? AppColors.darkBorder : AppColors.lightBorder,
            thumbColor: isDark ? AppColors.primaryLight : AppColors.primary,
            overlayColor: (isDark ? AppColors.primaryLight : AppColors.primary)
                .withValues(alpha: 0.15),
            trackHeight: 5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          ),
          child: Slider(
            value: speed,
            min: 0.5,
            max: 2.0,
            divisions: 15,
            onChanged: onChanged,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: presets.map((preset) {
            final isCurrent = (speed - preset).abs() < 0.05;
            return InkWell(
              onTap: () => onChanged(preset),
              borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? (isDark
                          ? AppColors.darkActiveItemBg
                          : AppColors.primaryMuted)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                  border: Border.all(
                    color: isCurrent
                        ? (isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected)
                        : (isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder),
                    width: 1,
                  ),
                ),
                child: Text(
                  '${preset}x',
                  style: AppTypography.cardSubtitle.copyWith(
                    color: isCurrent
                        ? (isDark
                            ? AppColors.primaryLight
                            : AppColors.primaryDark)
                        : textSecondary,
                    fontWeight:
                        isCurrent ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 11,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
