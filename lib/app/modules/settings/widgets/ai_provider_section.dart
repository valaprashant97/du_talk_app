import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/enums/ai_provider.dart';
import 'settings_card.dart';
import 'settings_section_header.dart';

class AiProviderSection extends GetView<SettingsController> {
  const AiProviderSection({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SettingsSectionHeader(
            title: 'AI Intelligence Provider',
            subtitle:
                'Select between Ollama local on-device inference and OpenRouter cloud API',
          ),
          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // --- Provider Selector Cards ---
          Obx(() {
            final active = controller.activeAiProvider.value;

            return LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 620;

                final ollamaCard = _ProviderCard(
                  provider: AiProvider.ollama,
                  isSelected: active == AiProvider.ollama,
                  onTap: () => controller.setAiProvider(AiProvider.ollama),
                  title: 'Ollama (Local API)',
                  subtitle:
                      'Private on-device or local LAN models (e.g. Llama 3.2, Mistral). Free and offline.',
                  badgeText: 'Local / Offline',
                  icon: Icons.developer_board_rounded,
                );

                final openRouterCard = _ProviderCard(
                  provider: AiProvider.openRouter,
                  isSelected: active == AiProvider.openRouter,
                  onTap: () => controller.setAiProvider(AiProvider.openRouter),
                  title: 'OpenRouter (Cloud API)',
                  subtitle:
                      'Cloud gateway to top models (Llama 3.3, Claude, Gemini, DeepSeek). Requires API key.',
                  badgeText: 'Cloud Gateway',
                  icon: Icons.cloud_sync_rounded,
                );

                if (isNarrow) {
                  return Column(
                    children: [ollamaCard, AppSpacing.h12, openRouterCard],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: ollamaCard),
                    AppSpacing.w16,
                    Expanded(child: openRouterCard),
                  ],
                );
              },
            );
          }),

          AppSpacing.h20,
          Divider(height: 1, thickness: 1, color: dividerColor),
          AppSpacing.h20,

          // --- Active Provider Specific Configuration Fields ---
          Obx(() {
            final isOllama = controller.activeAiProvider.value == AiProvider.ollama;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Section Title & Badge
                Row(
                  children: [
                    Icon(
                      isOllama ? Icons.dns_rounded : Icons.vpn_key_rounded,
                      size: 18,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isOllama ? 'Ollama Configuration' : 'OpenRouter Configuration',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isOllama
                            ? Colors.green.withValues(alpha: 0.12)
                            : Colors.blue.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: isOllama
                              ? Colors.green.withValues(alpha: 0.3)
                              : Colors.blue.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        isOllama ? 'Local Daemon' : 'API Key Required',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isOllama ? Colors.green : Colors.blue,
                        ),
                      ),
                    ),
                  ],
                ),
                AppSpacing.h16,

                // If Ollama is selected: show Base URL and Model Name only
                if (isOllama) ...[
                  // Base URL Field
                  _buildFieldLabel(
                    context,
                    label: 'Base URL',
                    helper: 'Default: http://localhost:11434',
                    onReset: () {
                      controller.ollamaBaseUrlController.text =
                          AiProvider.ollama.defaultBaseUrl;
                    },
                  ),
                  const SizedBox(height: 6),
                  _buildTextField(
                    context,
                    controller: controller.ollamaBaseUrlController,
                    hintText: 'http://localhost:11434',
                    prefixIcon: Icons.link_rounded,
                  ),
                  AppSpacing.h16,

                  // Model Name Row with Fetch Button
                  Row(
                    children: [
                      Expanded(
                        child: _buildFieldLabel(
                          context,
                          label: 'Model Name',
                          helper: 'Enter or select local model (e.g. llama3.2, mistral, deepseek-r1)',
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: (controller.aiService?.isFetchingModels.value ?? false)
                            ? null
                            : () => controller.fetchAiModels(),
                        icon: (controller.aiService?.isFetchingModels.value ?? false)
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded, size: 14),
                        label: const Text('Fetch Models', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _buildTextField(
                    context,
                    controller: controller.ollamaModelController,
                    hintText: 'e.g. llama3.2, mistral, deepseek-r1',
                    prefixIcon: Icons.psychology_outlined,
                  ),
                  const SizedBox(height: 10),

                  // Quick Pick Model Chips
                  _buildModelChips(context),
                ] else ...[
                  // If OpenRouter is selected: show API Key only
                  _buildFieldLabel(
                    context,
                    label: 'API Key',
                    helper: 'Enter your OpenRouter API key (sk-or-v1-...). Stored with local encryption.',
                  ),
                  const SizedBox(height: 6),
                  _buildTextField(
                    context,
                    controller: controller.openRouterApiKeyController,
                    hintText: 'sk-or-v1-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx',
                    prefixIcon: Icons.lock_outline_rounded,
                    obscureText: !controller.isOpenRouterKeyVisible.value,
                    suffixIcon: IconButton(
                      icon: Icon(
                        controller.isOpenRouterKeyVisible.value
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 18,
                      ),
                      onPressed: controller.toggleOpenRouterKeyVisibility,
                      tooltip: 'Toggle key visibility',
                    ),
                  ),
                ],

                AppSpacing.h20,

                // Action Bar: Test Connection & Save Settings
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: (controller.aiService?.isTestingConnection.value ?? false)
                          ? null
                          : () => controller.testAiConnection(),
                      icon: (controller.aiService?.isTestingConnection.value ?? false)
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.speed_rounded, size: 16),
                      label: Text(
                        (controller.aiService?.isTestingConnection.value ?? false)
                            ? 'Testing...'
                            : 'Test Connection',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                      ),
                    ),
                    AppSpacing.w12,
                    OutlinedButton.icon(
                      onPressed: () => controller.saveAiSettings(),
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                      label: const Text('Save Settings', style: TextStyle(fontSize: 13)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                      ),
                    ),
                  ],
                ),

                // Status Banner
                if (controller.aiService?.lastConnectionStatus.value != null) ...[
                  AppSpacing.h16,
                  _buildStatusBanner(context),
                ],
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(
    BuildContext context, {
    required String label,
    required String helper,
    VoidCallback? onReset,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
              Text(
                helper,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
              ),
            ],
          ),
        ),
        if (onReset != null) ...[
          const SizedBox(width: 8),
          TextButton(
            onPressed: onReset,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            ),
            child: const Text('Reset', style: TextStyle(fontSize: 11)),
          ),
        ],
      ],
    );
  }

  Widget _buildTextField(
    BuildContext context, {
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fillBg = isDark ? AppColors.darkBackground : AppColors.lightCard;

    return TextField(
      controller: controller,
      obscureText: obscureText,
      style: TextStyle(
        fontSize: 13,
        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      ),
      decoration: InputDecoration(
        isDense: true,
        hintText: hintText,
        hintStyle: TextStyle(
          fontSize: 12.5,
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
        ),
        prefixIcon: Icon(prefixIcon, size: 16, color: AppColors.lightTextMuted),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: fillBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _buildModelChips(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final models = controller.aiService?.availableOllamaModels.isNotEmpty == true
        ? controller.aiService!.availableOllamaModels
        : AiProvider.ollama.recommendedModels;

    final selectedModel = controller.ollamaModelController.text;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: models.map((m) {
        final isSelected = selectedModel == m;
        return ActionChip(
          label: Text(m, style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500)),
          backgroundColor: isSelected
              ? AppColors.primary
              : (isDark ? AppColors.darkCard : AppColors.lightCard),
          labelStyle: TextStyle(
            color: isSelected
                ? Colors.white
                : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
          ),
          onPressed: () {
            controller.setOllamaModel(m);
          },
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
        );
      }).toList(),
    );
  }

  Widget _buildStatusBanner(BuildContext context) {
    final isSuccess = controller.aiService?.lastConnectionSuccess.value == true;
    final statusText = controller.aiService?.lastConnectionStatus.value ?? '';

    final bgColor = isSuccess
        ? Colors.green.withValues(alpha: 0.1)
        : Colors.red.withValues(alpha: 0.1);
    final borderColor = isSuccess
        ? Colors.green.withValues(alpha: 0.3)
        : Colors.red.withValues(alpha: 0.3);
    final iconColor = isSuccess ? Colors.green : Colors.red;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 18,
            color: iconColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              statusText,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: iconColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  final AiProvider provider;
  final bool isSelected;
  final VoidCallback onTap;
  final String title;
  final String subtitle;
  final String badgeText;
  final IconData icon;

  const _ProviderCard({
    required this.provider,
    required this.isSelected,
    required this.onTap,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isSelected
        ? (isDark ? AppColors.darkBorderSelected : AppColors.primary)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);

    final cardBg = isSelected
        ? (isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg)
        : (isDark ? AppColors.darkCard : AppColors.lightCard);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : (isDark ? AppColors.darkBackground : Colors.white),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: isSelected
                        ? Colors.white
                        : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        ),
                      ),
                      Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? AppColors.primary : AppColors.lightTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      width: 2,
                    ),
                    color: isSelected ? AppColors.primary : Colors.transparent,
                  ),
                  child: isSelected
                      ? const Center(
                          child: Icon(Icons.check, size: 12, color: Colors.white),
                        )
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
