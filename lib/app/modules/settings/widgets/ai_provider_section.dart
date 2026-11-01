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
          // Header with integrated segmented tabs on the right
          Obx(() {
            final active = controller.activeAiProvider.value;

            return SettingsSectionHeader(
              title: 'AI Intelligence Provider',
              subtitle:
                  'Select between Ollama local on-device inference and OpenRouter cloud API',
              trailing: _buildProviderTabs(context, isDark, active),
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
                    ElevatedButton(
                      onPressed: (controller.aiService?.isTestingConnection.value ?? false)
                          ? null
                          : () => controller.testAiConnection(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                      ),
                      child: (controller.aiService?.isTestingConnection.value ?? false)
                          ? const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Testing...',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ],
                            )
                          : const Text(
                              'Test Connection',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                    ),
                    AppSpacing.w12,
                    OutlinedButton(
                      onPressed: () => controller.saveAiSettings(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                      ),
                      child: const Text('Save Settings', style: TextStyle(fontSize: 13)),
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
  Widget _buildProviderTabs(
      BuildContext context, bool isDark, AiProvider active) {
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
          children: AiProvider.values.map((provider) {
            final isSelected = active == provider;

            return _ProviderTabItem(
              provider: provider,
              isSelected: isSelected,
              isDark: isDark,
              onTap: () => controller.setAiProvider(provider),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _ProviderTabItem extends StatefulWidget {
  final AiProvider provider;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _ProviderTabItem({
    required this.provider,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_ProviderTabItem> createState() => _ProviderTabItemState();
}

class _ProviderTabItemState extends State<_ProviderTabItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final isSelected = widget.isSelected;

    final selectedBg =
        isDark ? AppColors.darkActiveItemBg : AppColors.primary;
    final hoverBg =
        isDark ? AppColors.darkHover : AppColors.lightActiveItemBg;

    final selectedTextColor =
        isDark ? AppColors.darkTextPrimary : Colors.white;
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
          message: widget.provider.label,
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
              widget.provider.displayName,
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
