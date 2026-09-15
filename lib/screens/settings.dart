import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../core/app_colors.dart';
import '../core/app_spacing.dart';
import '../core/app_typography.dart';
import 'widgets/ai_voice_section.dart';
import 'widgets/appearance_section.dart';

/// Professional desktop settings screen for DuTalk.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
  
    // Ensure controller is registered
    if (!Get.isRegistered<SettingsController>()) {
      Get.put(SettingsController());
    }

    final scrollController = ScrollController();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Scrollbar(
        controller: scrollController,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl,
            vertical: AppSpacing.xl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Page Header Intro
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Settings',
                              style: AppTypography.settingsHeaderTitle.copyWith(
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lightTextPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Manage your interface appearance and AI speech coach preferences',
                              style:
                                  AppTypography.settingsHeaderSubtitle.copyWith(
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppSpacing.w16,
                    ],
                  ),

                  AppSpacing.h24,

                  // 1. Appearance & Theme Section
                  const AppearanceSection(),

                  AppSpacing.h24,

                  // 2. AI Coach Voice Section
                  const AiVoiceSection(),

                  AppSpacing.h32,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
