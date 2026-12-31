import 'dart:math' as math;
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

                  // Model Name Editable Combo Box + Refresh Button
                  _buildFieldLabel(
                    context,
                    label: 'Model Name',
                    helper:
                        'Select an installed Ollama model or enter a model tag (e.g. llama3.2:1b)',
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
                        backgroundColor: isDark
                            ? AppColors.darkActiveItemBg
                            : AppColors.lightActiveItemBg,
                        foregroundColor: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                          side: BorderSide(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorderSelected.withValues(alpha: 0.35),
                          ),
                        ),
                      ),
                      child: (controller.aiService?.isTestingConnection.value ?? false)
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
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
            fontSize: 12,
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

    final String hintText;
    if (isFetching && installed.isEmpty) {
      hintText = 'Loading installed models...';
    } else if (installed.isEmpty) {
      hintText = 'Enter model name (e.g. llama3.2:1b)';
    } else {
      hintText = 'Select or type model name (e.g. llama3.2:1b)';
    }

    return _EditableOllamaModelField(
      textController: controller.ollamaModelController,
      installedModels: installed,
      selectedModel: selected,
      hintText: hintText,
      isDark: isDark,
      onChanged: (val) => controller.aiService?.setOllamaModel(val),
      onSelectModel: (model) => controller.setOllamaModel(model),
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

class _EditableOllamaModelField extends StatefulWidget {
  final TextEditingController textController;
  final List<String> installedModels;
  final String selectedModel;
  final String hintText;
  final bool isDark;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSelectModel;

  const _EditableOllamaModelField({
    required this.textController,
    required this.installedModels,
    required this.selectedModel,
    required this.hintText,
    required this.isDark,
    required this.onChanged,
    required this.onSelectModel,
  });

  @override
  State<_EditableOllamaModelField> createState() =>
      _EditableOllamaModelFieldState();
}

class _EditableOllamaModelFieldState extends State<_EditableOllamaModelField> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _isOpen = false;

  @override
  void dispose() {
    _removeOverlay(notify: false);
    super.dispose();
  }

  void _toggleMenu() {
    if (_isOpen) {
      _removeOverlay();
    } else {
      _showOverlay();
    }
  }

  void _removeOverlay({bool notify = true}) {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (_isOpen) {
      _isOpen = false;
      if (notify && mounted) {
        setState(() {});
      }
    }
  }

  void _showOverlay() {
    if (_overlayEntry != null || widget.installedModels.isEmpty) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;

    final size = renderBox.size;
    final position = renderBox.localToGlobal(Offset.zero);
    final screenHeight = MediaQuery.of(context).size.height;
    final spaceBelow = screenHeight - (position.dy + size.height) - 16;
    final maxHeight = math.min(
      240.0,
      math.max(96.0, spaceBelow),
    );

    final isDark = widget.isDark;
    final surfaceColor = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    _isOpen = true;
    if (mounted) setState(() {});

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removeOverlay,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.bottomLeft,
              followerAnchor: Alignment.topLeft,
              offset: const Offset(0, 6),
              child: Material(
                color: Colors.transparent,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: size.width,
                    maxWidth: size.width,
                    maxHeight: maxHeight,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      border: Border.all(color: borderColor, width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.45 : 0.12,
                          ),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        shrinkWrap: true,
                        itemCount: widget.installedModels.length,
                        itemBuilder: (ctx, index) {
                          final modelName = widget.installedModels[index];
                          final isSelected =
                              modelName.toLowerCase() ==
                              widget.selectedModel.toLowerCase();
                          return _EditableOllamaModelOptionTile(
                            modelName: modelName,
                            isSelected: isSelected,
                            isDark: isDark,
                            onTap: () {
                              _removeOverlay();
                              widget.onSelectModel(modelName);
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fillBg = isDark ? AppColors.darkBackground : AppColors.lightCard;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final mutedColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return CompositedTransformTarget(
      link: _layerLink,
      child: SizedBox(
        height: 44,
        child: TextField(
          key: const Key('ollama_model_text_field'),
          controller: widget.textController,
          onChanged: widget.onChanged,
          style: TextStyle(fontSize: 13, color: textColor),
          decoration: InputDecoration(
            isDense: true,
            hintText: widget.hintText,
            hintStyle: TextStyle(fontSize: 12.5, color: mutedColor),
            prefixIcon: Icon(
              Icons.psychology_outlined,
              size: 16,
              color: AppColors.lightTextMuted,
            ),
            suffixIcon: IconButton(
              key: const Key('ollama_model_dropdown'),
              tooltip: 'Select installed model',
              onPressed:
                  widget.installedModels.isEmpty ? null : _toggleMenu,
              icon: Icon(
                _isOpen
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: mutedColor,
              ),
            ),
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
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
          ),
        ),
      ),
    );
  }
}

class _EditableOllamaModelOptionTile extends StatefulWidget {
  final String modelName;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _EditableOllamaModelOptionTile({
    required this.modelName,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_EditableOllamaModelOptionTile> createState() =>
      _EditableOllamaModelOptionTileState();
}

class _EditableOllamaModelOptionTileState
    extends State<_EditableOllamaModelOptionTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final selectedBg = isDark
        ? AppColors.darkActiveItemBg
        : AppColors.primary.withValues(alpha: 0.1);
    final hoverBg = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.black.withValues(alpha: 0.04);
    final textColor = widget.isSelected
        ? (isDark ? AppColors.darkTextPrimary : AppColors.primary)
        : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          color: widget.isSelected
              ? selectedBg
              : (_isHovered ? hoverBg : Colors.transparent),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.modelName,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        widget.isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: textColor,
                  ),
                ),
              ),
              if (widget.isSelected) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
