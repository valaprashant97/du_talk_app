import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/widgets/app_dropdown.dart';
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
                // If Ollama is selected: show Base URL and Model Name only
                if (isOllama) ...[
                  // Base URL Field
                  _buildFieldLabel(
                    context,
                    label: 'Base URL',
                    helper: 'Default: http://localhost:11434',
                  ),
                  const SizedBox(height: 6),
                  _buildTextField(
                    context,
                    controller: controller.ollamaBaseUrlController,
                    hintText: 'http://localhost:11434',
                    prefixIcon: Icons.link_rounded,
                  ),
                  AppSpacing.h16,

                  // Model Name Dropdown + Refresh Button
                  _buildFieldLabel(
                    context,
                    label: 'Model Name',
                    helper:
                        'Select an installed Ollama model from /api/tags',
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _buildOllamaModelDropdown(context, isDark),
                      ),
                      AppSpacing.w8,
                      Tooltip(
                        message: 'Refresh installed models from Ollama',
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            key: const Key('refresh_ollama_models_btn'),
                            onPressed:
                                (controller.aiService?.isFetchingModels.value ??
                                        false)
                                    ? null
                                    : () => controller.fetchAiModels(),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusSm,
                                ),
                              ),
                            ),
                            icon: (controller.aiService?.isFetchingModels.value ??
                                    false)
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text(
                              'Refresh',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  _buildOllamaModelStatusNote(context, isDark),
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
                  AppSpacing.h16,
                  _buildFieldLabel(
                    context,
                    label: 'Model Name',
                    helper: 'Configured OpenRouter model (e.g. google/gemma-4-26b-a4b-it:free)',
                  ),
                  const SizedBox(height: 6),
                  _buildTextField(
                    context,
                    controller: controller.openRouterModelController,
                    hintText: 'e.g. google/gemma-4-26b-a4b-it:free',
                    prefixIcon: Icons.psychology_outlined,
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
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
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
    );
  }

  Widget _buildTextField(
    BuildContext context, {
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fillBg = isDark ? AppColors.darkBackground : AppColors.lightCard;

    return TextField(
      controller: controller,
      obscureText: obscureText,
      onChanged: onChanged,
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

  Widget _buildOllamaModelDropdown(BuildContext context, bool isDark) {
    final ai = controller.aiService;
    final installed = ai?.availableOllamaModels.toList() ?? <String>[];
    final selected = ai?.ollamaModel.value.trim() ?? '';
    final isFetching = ai?.isFetchingModels.value ?? false;

    String? matchedValue;
    if (selected.isNotEmpty) {
      for (final m in installed) {
        if (m.toLowerCase() == selected.toLowerCase()) {
          matchedValue = m;
          break;
        }
      }
    }

    final bgColor = isDark ? AppColors.darkBackground : AppColors.lightCard;
    final mutedColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final String hintLabel;
    if (isFetching && installed.isEmpty) {
      hintLabel = 'Loading installed models...';
    } else if (installed.isEmpty) {
      hintLabel = 'No installed models found';
    } else if (selected.isNotEmpty && matchedValue == null) {
      hintLabel = '$selected (not installed)';
    } else {
      hintLabel = 'Select an installed model';
    }

    final items = <DropdownMenuItem<String>>[];
    if (installed.isEmpty) {
      items.add(
        DropdownMenuItem<String>(
          value: '',
          child: Text(
            hintLabel,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: mutedColor),
          ),
        ),
      );
    } else {
      if (matchedValue == null) {
        items.add(
          DropdownMenuItem<String>(
            value: selected,
            child: Text(
              hintLabel,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: mutedColor),
            ),
          ),
        );
      }
      for (final modelName in installed) {
        items.add(
          DropdownMenuItem<String>(
            value: modelName,
            child: Text(
              modelName,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    }

    final effectiveValue =
        installed.isEmpty ? '' : (matchedValue ?? selected);

    return AppDropdown<String>(
      key: const Key('ollama_model_dropdown'),
      value: effectiveValue,
      items: items,
      leadingIcon: Icons.psychology_outlined,
      height: 44,
      maxMenuHeight: 240,
      backgroundColor: bgColor,
      onChanged: (value) {
        if (value != null &&
            value.isNotEmpty &&
            installed.contains(value)) {
          controller.setOllamaModel(value);
        }
      },
    );
  }

  Widget _buildOllamaModelStatusNote(BuildContext context, bool isDark) {
    final ai = controller.aiService;
    final installed = ai?.availableOllamaModels ?? <String>[];
    final isFetching = ai?.isFetchingModels.value ?? false;
    final fetchError = controller.ollamaModelsError.value;
    final selected = ai?.ollamaModel.value.trim() ?? '';
    final mutedColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    if (fetchError != null && fetchError.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          fetchError,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.error,
            height: 1.35,
          ),
        ),
      );
    }

    if (!isFetching && installed.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          'No installed models found. Run `ollama pull llama3.2:1b` and click Refresh.',
          style: TextStyle(fontSize: 11.5, color: mutedColor, height: 1.35),
        ),
      );
    }

    if (selected.isNotEmpty &&
        installed.isNotEmpty &&
        !installed.any((m) => m.toLowerCase() == selected.toLowerCase())) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          'Configured model "$selected" is not installed. Select an available model above or run `ollama pull $selected`.',
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xFFF59E0B),
            height: 1.35,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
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
