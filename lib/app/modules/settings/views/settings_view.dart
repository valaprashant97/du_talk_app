import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/page_header.dart';
import '../widgets/ai_provider_section.dart';
import '../widgets/ai_voice_section.dart';
import '../widgets/appearance_section.dart';
import '../widgets/whisper_stt_section.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final ScrollController _scrollController = ScrollController();

  SettingsController get controller => Get.find<SettingsController>();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dividerColor = AppColors.border(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < AppSpacing.compactBreakpoint;
          final padding = isCompact
              ? AppSpacing.pagePaddingCompact
              : AppSpacing.pagePaddingDesktop;

          return Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.all(padding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.contentMaxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PageHeader(
                        title: 'Settings',
                        subtitle:
                            'Manage your interface appearance, AI intelligence provider, and coach preferences',
                        trailing: Tooltip(
                          message: 'Reset all settings to default',
                          child: AppButton(
                            label: 'Reset Defaults',
                            variant: AppButtonVariant.secondary,
                            onPressed: () => controller.resetDefaults(),
                          ),
                        ),
                      ),
                      AppSpacing.h24,
                      Divider(height: 1, thickness: 1, color: dividerColor),
                      AppSpacing.h24,
                      const AppearanceSection(),
                      AppSpacing.h24,
                      const AiProviderSection(),
                      AppSpacing.h24,
                      const WhisperSttSection(),
                      AppSpacing.h24,
                      const AiVoiceSection(),
                      AppSpacing.h32,
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
