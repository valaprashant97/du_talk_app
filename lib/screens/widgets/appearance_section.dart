import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/settings_controller.dart';
import '../../core/app_colors.dart';
import '../../core/app_spacing.dart';
import 'settings_card.dart';
import 'settings_section_header.dart';
import 'theme_mode_card.dart';

class AppearanceSection extends GetView<SettingsController> {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SettingsSectionHeader(
            icon: Icons.palette_outlined,
            title: 'Appearance & Theme',
            subtitle:
                'Customize DuTalk’s interface theme to match your desktop environment',
            badgeText: 'Interface',
          ),
          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,
          Obx(() {
                final currentMode = controller.themeMode.value;

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 580;

                    final cards = [
                      ThemeModeCard(
                        mode: ThemeMode.system,
                        isSelected: currentMode == ThemeMode.system,
                        onTap: () => controller.setThemeMode(ThemeMode.system),
                        title: 'System Default',
                        description: 'Match operating system',
                        icon: Icons.brightness_auto_rounded,
                      ),
                      ThemeModeCard(
                        mode: ThemeMode.light,
                        isSelected: currentMode == ThemeMode.light,
                        onTap: () => controller.setThemeMode(ThemeMode.light),
                        title: 'Light',
                        description: 'Crisp & clear daylight UI',
                        icon: Icons.light_mode_rounded,
                      ),
                      ThemeModeCard(
                        mode: ThemeMode.dark,
                        isSelected: currentMode == ThemeMode.dark,
                        onTap: () => controller.setThemeMode(ThemeMode.dark),
                        title: 'Dark',
                        description: 'Obsidian theme for focus',
                        icon: Icons.dark_mode_rounded,
                      ),
                    ];

                    if (isNarrow) {
                      return Column(
                        children: cards.map((card) {
                          return Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.md),
                            child: card,
                          );
                        }).toList(),
                      );
                    }

                    return Row(
                      children: cards.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final card = entry.value;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: idx < cards.length - 1 ? AppSpacing.md : 0,
                            ),
                            child: card,
                          ),
                        );
                      }).toList(),
                    );
                  },
                );
              }),
            ],
          ),
        );
  }
}
