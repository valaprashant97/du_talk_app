import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/session_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_spacing.dart';
import '../settings_card.dart';
import 'desktop_form_components.dart';
import 'session_bottom_bar.dart';

/// Dynamic configuration form for "English Conversation" practice mode.
class EnglishConversationForm extends GetView<SessionController> {
  const EnglishConversationForm({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'English Conversation Configuration',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Customize speaking topics, AI coach demeanor, feedback intensity and response style',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),

          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // 2-Column Responsive Desktop Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final isTwoColumn = constraints.maxWidth >= 600;

              final topicField = Obx(
                () => DesktopDropdownField<String>(
                  label: 'Conversation Topic',
                  leadingIcon: Icons.topic_rounded,
                  value: controller.selectedTopic.value,
                  items: SessionController.conversationTopics.map((topic) {
                    return DropdownMenuItem<String>(
                      value: topic,
                      child: Text(topic),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setTopic(val);
                  },
                ),
              );

              final personalityField = Obx(
                () => DesktopDropdownField<AiPersonality>(
                  label: 'AI Coach Personality',
                  leadingIcon: Icons.psychology_rounded,
                  value: controller.selectedPersonality.value,
                  items: AiPersonality.values.map((p) {
                    return DropdownMenuItem<AiPersonality>(
                      value: p,
                      child: Text(p.label),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setPersonality(val);
                  },
                ),
              );

              final dialectField = Obx(
                () => DesktopDropdownField<LanguageDialect>(
                  label: 'Language / Dialect',
                  leadingIcon: Icons.translate_rounded,
                  value: controller.selectedDialect.value,
                  items: LanguageDialect.values.map((d) {
                    return DropdownMenuItem<LanguageDialect>(
                      value: d,
                      child: Text(d.label),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setDialect(val);
                  },
                ),
              );

              final correctionModeField = Obx(
                () => DesktopDropdownField<CorrectionMode>(
                  label: 'Correction Mode',
                  leadingIcon: Icons.spellcheck_rounded,
                  value: controller.selectedCorrectionMode.value,
                  items: CorrectionMode.values.map((m) {
                    return DropdownMenuItem<CorrectionMode>(
                      value: m,
                      child: Text(m.label),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setCorrectionMode(val);
                  },
                ),
              );

              final styleField = Obx(
                () => DesktopDropdownField<ConversationStyle>(
                  label: 'Conversation Style',
                  leadingIcon: Icons.forum_rounded,
                  value: controller.selectedConversationStyle.value,
                  items: ConversationStyle.values.map((s) {
                    return DropdownMenuItem<ConversationStyle>(
                      value: s,
                      child: Text(s.label),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setConversationStyle(val);
                  },
                ),
              );

              final responseStyleField = Obx(
                () => DesktopDropdownField<AiResponseStyle>(
                  label: 'AI Response Style',
                  leadingIcon: Icons.speed_rounded,
                  value: controller.selectedResponseStyle.value,
                  items: AiResponseStyle.values.map((r) {
                    return DropdownMenuItem<AiResponseStyle>(
                      value: r,
                      child: Text(r.label),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) controller.setResponseStyle(val);
                  },
                ),
              );

              // Custom topic field dynamically revealed
              final customTopicWidget = Obx(() {
                if (!controller.isCustomTopic) return const SizedBox.shrink();

                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.lg),
                  child: DesktopTextField(
                    label: 'Custom Topic Details',
                    hintText: 'e.g. Discussing the future of artificial intelligence in healthcare',
                    leadingIcon: Icons.edit_note_rounded,
                    controller: controller.customTopicController,
                  ),
                );
              });

              if (isTwoColumn) {
                return Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: topicField),
                        AppSpacing.w20,
                        Expanded(child: personalityField),
                      ],
                    ),
                    customTopicWidget,
                    AppSpacing.h20,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: dialectField),
                        AppSpacing.w20,
                        Expanded(child: correctionModeField),
                      ],
                    ),
                    AppSpacing.h20,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: styleField),
                        AppSpacing.w20,
                        Expanded(child: responseStyleField),
                      ],
                    ),
                  ],
                );
              } else {
                return Column(
                  children: [
                    topicField,
                    customTopicWidget,
                    AppSpacing.h16,
                    personalityField,
                    AppSpacing.h16,
                    dialectField,
                    AppSpacing.h16,
                    correctionModeField,
                    AppSpacing.h16,
                    styleField,
                    AppSpacing.h16,
                    responseStyleField,
                  ],
                );
              }
            },
          ),

          AppSpacing.h24,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // Difficulty Level
          Obx(
            () => PillSegmentSelector<DifficultyLevel>(
              label: 'Fluency & Vocabulary Difficulty',
              selectedValue: controller.englishDifficulty.value,
              options: DifficultyLevel.values.map((lvl) {
                return PillOption<DifficultyLevel>(
                  value: lvl,
                  label: lvl.label,
                );
              }).toList(),
              onSelected: controller.setEnglishDifficulty,
            ),
          ),

          AppSpacing.h24,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // Bottom Action Bar (Merged into Card)
          SessionBottomBar(
            onStart: controller.startPractice,
            isEmbedded: true,
          ),
        ],
      ),
    );
  }
}
