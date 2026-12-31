import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/enums/practice_enums.dart';
import 'settings_card.dart';
import 'settings_section_header.dart';
import 'test_voice_tile.dart';
import 'voice_slider_tile.dart';

class AiVoiceSection extends GetView<SettingsController> {
  const AiVoiceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final currentVoice = controller.selectedVoice.value;

            return SettingsSectionHeader(
              title: 'AI Coach Voice',
              subtitle:
                  'Configure voice persona, listening volume, pace, and test real-time speech',
              trailing: _buildVoiceTabs(context, isDark, currentVoice),
            );
          }),
          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          Obx(
            () => VoiceVolumeSliderTile(
              volume: controller.voiceVolume.value,
              isMuted: controller.isMuted.value,
              onChanged: controller.setVolume,
              onToggleMute: controller.toggleMute,
            ),
          ),

          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          Obx(
            () => SpeechSpeedSliderTile(
              speed: controller.speechSpeed.value,
              onChanged: controller.setSpeechSpeed,
            ),
          ),

          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          Obx(
            () => TestVoiceTile(
              isPlaying: controller.isPlayingTestVoice.value,
              selectedVoice: controller.selectedVoice.value,
              volume: controller.voiceVolume.value,
              speed: controller.speechSpeed.value,
              isMuted: controller.isMuted.value,
              onTogglePlay: controller.toggleTestVoice,
              samplePhrase: SettingsController.samplePhrase,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceTabs(
      BuildContext context, bool isDark, CoachVoiceGender currentVoice) {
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
          children: CoachVoiceGender.values.map((gender) {
            final isSelected = currentVoice == gender;
            final label =
                gender == CoachVoiceGender.male ? 'Male Voice' : 'Female Voice';
            final tooltip = gender == CoachVoiceGender.male
                ? controller.maleVoiceTag
                : controller.femaleVoiceTag;

            return _VoiceTabItem(
              label: label,
              tooltip: tooltip,
              isSelected: isSelected,
              isDark: isDark,
              onTap: () => controller.setVoiceGender(gender),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _VoiceTabItem extends StatefulWidget {
  final String label;
  final String tooltip;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _VoiceTabItem({
    required this.label,
    required this.tooltip,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_VoiceTabItem> createState() => _VoiceTabItemState();
}

class _VoiceTabItemState extends State<_VoiceTabItem> {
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

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Tooltip(
          message: widget.tooltip,
          waitDuration: const Duration(milliseconds: 300),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minWidth: 96),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            decoration: BoxDecoration(
              color: isSelected
                  ? selectedBg
                  : (_isHovered ? hoverBg : Colors.transparent),
              borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
              border: isSelected
                  ? Border.all(
                      color: isDark
                          ? AppColors.darkBorderSelected.withValues(alpha: 0.45)
                          : AppColors.lightBorderSelected.withValues(alpha: 0.3),
                      width: 1,
                    )
                  : Border.all(color: Colors.transparent, width: 1),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color:
                            Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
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
                    : (_isHovered
                        ? (isDark ? Colors.white : AppColors.lightTextPrimary)
                        : idleTextColor),
                letterSpacing: -0.1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
