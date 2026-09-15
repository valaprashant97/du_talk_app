import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/settings_controller.dart';
import '../../core/app_colors.dart';
import '../../core/app_spacing.dart';
import '../../core/app_typography.dart';
import 'settings_card.dart';
import 'settings_section_header.dart';
import 'test_voice_tile.dart';
import 'voice_gender_card.dart';
import 'voice_slider_tile.dart';

class AiVoiceSection extends GetView<SettingsController> {
  const AiVoiceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionHeader(
          icon: Icons.record_voice_over_outlined,
          title: 'AI Coach Voice',
          subtitle:
              'Configure voice persona, listening volume, pace, and test real-time speech',
          badgeText: 'Speech Engine',
        ),
        AppSpacing.h16,
        SettingsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Voice Gender Selection
              Text(
                'Coach Persona & Gender',
                style: AppTypography.settingLabel.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Select between male and female natural acoustic profiles for speech practice.',
                style: AppTypography.cardSubtitle.copyWith(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
              AppSpacing.h12,
              Obx(() {
                final currentVoice = controller.selectedVoice.value;

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 620;

                    final maleCard = VoiceGenderCard(
                      gender: CoachVoiceGender.male,
                      isSelected: currentVoice == CoachVoiceGender.male,
                      onTap: () =>
                          controller.setVoiceGender(CoachVoiceGender.male),
                      name: 'Male Voice',
                      persona: 'Confident, calm and resonant pacing',
                      toneTag: 'James • US Accent',
                      icon: Icons.male,
                    );

                    final femaleCard = VoiceGenderCard(
                      gender: CoachVoiceGender.female,
                      isSelected: currentVoice == CoachVoiceGender.female,
                      onTap: () =>
                          controller.setVoiceGender(CoachVoiceGender.female),
                      name: 'Female Voice',
                      persona: 'Warm, dynamic and articulate delivery',
                      toneTag: 'Sophia • US Accent',
                      icon: Icons.female,
                    );

                    if (isNarrow) {
                      return Column(
                        children: [
                          maleCard,
                          AppSpacing.h12,
                          femaleCard,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: maleCard),
                        AppSpacing.w16,
                        Expanded(child: femaleCard),
                      ],
                    );
                  },
                );
              }),

              AppSpacing.h20,
              Divider(height: 1, thickness: 1, color: dividerColor),
              AppSpacing.h20,

              // 2. Voice Volume Slider
              Obx(() => VoiceVolumeSliderTile(
                    volume: controller.voiceVolume.value,
                    isMuted: controller.isMuted.value,
                    onChanged: controller.setVolume,
                    onToggleMute: controller.toggleMute,
                  )),

              AppSpacing.h20,
              Divider(height: 1, thickness: 1, color: dividerColor),
              AppSpacing.h20,

              // 3. Speech Speed Slider
              Obx(() => SpeechSpeedSliderTile(
                    speed: controller.speechSpeed.value,
                    onChanged: controller.setSpeechSpeed,
                  )),

              AppSpacing.h20,
              Divider(height: 1, thickness: 1, color: dividerColor),
              AppSpacing.h20,

              // 4. Test Voice Player
              Obx(() => TestVoiceTile(
                    isPlaying: controller.isPlayingTestVoice.value,
                    selectedVoice: controller.selectedVoice.value,
                    volume: controller.voiceVolume.value,
                    speed: controller.speechSpeed.value,
                    isMuted: controller.isMuted.value,
                    onTogglePlay: controller.toggleTestVoice,
                    samplePhrase: SettingsController.samplePhrase,
                  )),
            ],
          ),
        ),
      ],
    );
  }
}
