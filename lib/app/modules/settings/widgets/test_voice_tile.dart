import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../data/enums/practice_enums.dart';

class TestVoiceTile extends StatefulWidget {
  final bool isPlaying;
  final CoachVoiceGender selectedVoice;
  final double volume;
  final double speed;
  final bool isMuted;
  final VoidCallback onTogglePlay;
  final String samplePhrase;

  const TestVoiceTile({
    super.key,
    required this.isPlaying,
    required this.selectedVoice,
    required this.volume,
    required this.speed,
    required this.isMuted,
    required this.onTogglePlay,
    required this.samplePhrase,
  });

  @override
  State<TestVoiceTile> createState() => _TestVoiceTileState();
}

class _TestVoiceTileState extends State<TestVoiceTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _waveController;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    if (widget.isPlaying) {
      _waveController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant TestVoiceTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !oldWidget.isPlaying) {
      _waveController.repeat();
    } else if (!widget.isPlaying && oldWidget.isPlaying) {
      _waveController.stop();
      _waveController.reset();
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  Widget _buildWaveformBar(int index, double baseHeight, bool isDark) {
    return AnimatedBuilder(
      animation: _waveController,
      builder: (context, child) {
        double currentHeight = baseHeight;
        if (widget.isPlaying) {
          final phase = (index * 0.45) + (_waveController.value * 2 * math.pi);
          final wave = (math.sin(phase) + 1.0) / 2.0;
          currentHeight = 6.0 + (wave * 22.0);
        }

        return Container(
          width: 3.5,
          height: currentHeight,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: widget.isPlaying
                ? AppColors.primary
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final voiceName = widget.selectedVoice == CoachVoiceGender.male
        ? 'Male Voice'
        : 'Female Voice';
    final volText = widget.isMuted
        ? 'Muted'
        : '${(widget.volume * 100).round()}% Vol';
    final speedText = '${widget.speed.toStringAsFixed(2)}x Speed';

    final barBaseHeights = [6.0, 10.0, 14.0, 18.0, 12.0, 8.0, 16.0, 10.0, 6.0];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: widget.isPlaying
              ? AppColors.primary.withValues(alpha: 0.5)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: List.generate(
                    barBaseHeights.length,
                    (i) => _buildWaveformBar(i, barBaseHeights[i], isDark),
                  ),
                ),
              ),
              AppSpacing.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          widget.isPlaying
                              ? 'Playing sample...'
                              : 'Test AI Coach Voice',
                          style: AppTypography.cardTitle.copyWith(
                            color: widget.isPlaying
                                ? (isDark
                                    ? AppColors.primaryLight
                                    : AppColors.primaryDark)
                                : textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$voiceName • $volText • $speedText',
                      style: AppTypography.cardSubtitle.copyWith(
                        color: textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: widget.onTogglePlay,
                icon: Icon(
                  widget.isPlaying
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded,
                  size: 18,
                  color: widget.isPlaying
                      ? Colors.white
                      : (isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary),
                ),
                label: Text(
                  widget.isPlaying ? 'Stop Voice' : 'Test Voice',
                  style: AppTypography.badgeText.copyWith(
                    color: widget.isPlaying
                        ? Colors.white
                        : (isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.isPlaying
                      ? AppColors.error
                      : (isDark
                          ? AppColors.darkActiveItemBg
                          : AppColors.lightActiveItemBg),
                  foregroundColor: widget.isPlaying
                      ? Colors.white
                      : (isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    side: widget.isPlaying
                        ? BorderSide.none
                        : BorderSide(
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
        ],
      ),
    );
  }
}
