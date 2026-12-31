import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../data/enums/ai_provider.dart';
import '../controllers/onboarding_controller.dart';

class OnboardingAiStep extends GetView<OnboardingController> {
  const OnboardingAiStep({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final borderColor = AppColors.border(context);
    final primaryText = AppColors.textPrimary(context);
    final secondaryText = AppColors.textSecondary(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final stackHeader = constraints.maxWidth < 500;
            final titleBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Provider',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose Ollama (local) or OpenRouter (cloud) and test the connection.',
                  style: TextStyle(
                    fontSize: 13,
                    color: secondaryText,
                  ),
                ),
              ],
            );

            final tabs = Obx(
              () => _buildProviderTabs(
                context,
                isDark,
                controller.activeAiProvider.value,
              ),
            );

            if (stackHeader) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleBlock,
                  AppSpacing.h12,
                  tabs,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: titleBlock),
                AppSpacing.w16,
                tabs,
              ],
            );
          },
        ),
        AppSpacing.h20,
        Divider(height: 1, thickness: 1, color: borderColor),
        AppSpacing.h20,
        Obx(() {
          final isOllama = controller.activeAiProvider.value == AiProvider.ollama;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isOllama)
                _buildOllamaFields(context, isDark)
              else
                _buildOpenRouterFields(context, isDark),
              AppSpacing.h20,
              _buildTestConnectionRow(context, isDark),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildProviderTabs(
    BuildContext context,
    bool isDark,
    AiProvider active,
  ) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final containerBg = isDark ? AppColors.darkCard : AppColors.lightCard;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: AiProvider.values.map((provider) {
          final isSelected = active == provider;
          final selectedBg = isDark
              ? AppColors.darkActiveItemBg
              : AppColors.lightActiveItemBg;
          return GestureDetector(
            key: Key('onboarding_provider_${provider.name}'),
            onTap: () => controller.setAiProvider(provider),
            behavior: HitTestBehavior.opaque,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                constraints: const BoxConstraints(minWidth: 96),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? selectedBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                  border: isSelected
                      ? Border.all(
                          color: isDark
                              ? AppColors.darkBorderSelected
                                  .withValues(alpha: 0.45)
                              : AppColors.lightBorderSelected
                                  .withValues(alpha: 0.3),
                        )
                      : Border.all(color: Colors.transparent),
                ),
                child: Text(
                  provider.displayName,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? AppColors.textPrimary(context)
                        : AppColors.textSecondary(context),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildOllamaFields(BuildContext context, bool isDark) {
    final isFetching = controller.isFetchingOllamaModels.value;
    final installed = controller.availableOllamaModels.toList();
    final fillBg = isDark ? AppColors.darkBackground : AppColors.lightCard;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(
          context,
          label: 'Base URL',
          helper: 'Default: http://localhost:11434',
        ),
        const SizedBox(height: 6),
        _buildTextField(
          context,
          key: const Key('onboarding_ollama_url_field'),
          textController: controller.ollamaBaseUrlCtrl,
          hintText: 'http://localhost:11434',
          prefixIcon: Icons.link_rounded,
          onChanged: controller.onOllamaBaseUrlChanged,
        ),
        AppSpacing.h16,

        _buildFieldLabel(
          context,
          label: 'Installed Model',
          helper: installed.isNotEmpty
              ? 'Select an installed model from the list below'
              : 'No installed models detected yet',
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: installed.isNotEmpty
                  ? AppDropdown<String>(
                      key: const Key('onboarding_ollama_model_dropdown'),
                      value: installed
                              .contains(controller.ollamaModelCtrl.text.trim())
                          ? controller.ollamaModelCtrl.text.trim()
                          : installed.first,
                      leadingIcon: Icons.psychology_outlined,
                      height: 44,
                      maxMenuHeight: 220,
                      backgroundColor: fillBg,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      items: installed
                          .map(
                            (m) => DropdownMenuItem<String>(
                              value: m,
                              child: Text(
                                m,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) controller.selectOllamaModel(val);
                      },
                    )
                  : _buildTextField(
                      context,
                      key: const Key('onboarding_ollama_model_field'),
                      textController: controller.ollamaModelCtrl,
                      hintText: 'e.g. llama3.2:1b',
                      prefixIcon: Icons.psychology_outlined,
                      onChanged: controller.onOllamaModelChanged,
                    ),
            ),
            AppSpacing.w8,
            Tooltip(
              message: 'Refresh installed models from Ollama',
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  key: const Key('onboarding_refresh_ollama_btn'),
                  onPressed: isFetching ? null : controller.fetchOllamaModels,
                  icon: isFetching
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Refresh', style: TextStyle(fontSize: 12.5)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOpenRouterFields(BuildContext context, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(
          context,
          label: 'API Key',
          helper: 'Enter your OpenRouter API key. Stored encrypted locally.',
        ),
        const SizedBox(height: 6),
        _buildTextField(
          context,
          key: const Key('onboarding_openrouter_key_field'),
          textController: controller.openRouterApiKeyCtrl,
          hintText: 'sk-or-v1-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx',
          prefixIcon: Icons.lock_outline_rounded,
          obscureText: !controller.isOpenRouterKeyVisible.value,
          onChanged: controller.onOpenRouterApiKeyChanged,
          suffixIcon: IconButton(
            key: const Key('onboarding_toggle_key_visibility'),
            icon: Icon(
              controller.isOpenRouterKeyVisible.value
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
            ),
            onPressed: controller.toggleOpenRouterKeyVisibility,
            tooltip: controller.isOpenRouterKeyVisible.value
                ? 'Hide API key'
                : 'Show API key',
          ),
        ),
        AppSpacing.h16,
        _buildFieldLabel(
          context,
          label: 'Model Name',
          helper: 'e.g. google/gemma-4-26b-a4b-it:free',
        ),
        const SizedBox(height: 6),
        _buildTextField(
          context,
          key: const Key('onboarding_openrouter_model_field'),
          textController: controller.openRouterModelCtrl,
          hintText: 'google/gemma-4-26b-a4b-it:free',
          prefixIcon: Icons.psychology_outlined,
          onChanged: controller.onOpenRouterModelChanged,
        ),
      ],
    );
  }

  Widget _buildTestConnectionRow(BuildContext context, bool isDark) {
    final isTesting = controller.isTestingConnection.value;
    final isVerified = controller.isAiConnectionVerified.value;
    final statusMsg = controller.aiStatusMessage.value;
    final statusOk = controller.aiStatusIsSuccess.value;

    final Color badgeColor = isVerified
        ? AppColors.successFor(isDark)
        : (statusOk == false
            ? AppColors.errorFor(isDark)
            : AppColors.textMuted(context));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ElevatedButton.icon(
              key: const Key('onboarding_test_connection_btn'),
              onPressed: isTesting ? null : controller.testAiConnection,
              icon: isTesting
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    )
                  : const Icon(
                      Icons.wifi_tethering_rounded,
                      size: 16,
                    ),
              label: Text(
                isTesting ? 'Testing...' : 'Test Connection',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark
                    ? AppColors.darkActiveItemBg
                    : AppColors.lightActiveItemBg,
                foregroundColor: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  side: BorderSide(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorderSelected.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
            if (!isVerified && statusMsg == null)
              Text(
                'Test connection must succeed before continuing.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted(context),
                ),
              ),
          ],
        ),
        if (statusMsg != null && statusMsg.isNotEmpty) ...[
          AppSpacing.h12,
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(
                color: badgeColor.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isVerified
                      ? Icons.check_circle_outline_rounded
                      : Icons.error_outline_rounded,
                  size: 17,
                  color: badgeColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    statusMsg,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: badgeColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFieldLabel(
    BuildContext context, {
    required String label,
    required String helper,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary(context),
          ),
        ),
        Text(
          helper,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.textMuted(context),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(
    BuildContext context, {
    Key? key,
    required TextEditingController textController,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
  }) {
    final isDark = AppColors.isDark(context);
    final borderColor = AppColors.border(context);
    final fillBg = isDark ? AppColors.darkBackground : AppColors.lightCard;
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;

    return TextField(
      key: key,
      controller: textController,
      obscureText: obscureText,
      onChanged: onChanged,
      style: TextStyle(
        fontSize: 13,
        color: AppColors.textPrimary(context),
      ),
      decoration: InputDecoration(
        isDense: true,
        hintText: hintText,
        hintStyle: TextStyle(
          fontSize: 12.5,
          color: AppColors.textMuted(context),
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
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
    );
  }
}
