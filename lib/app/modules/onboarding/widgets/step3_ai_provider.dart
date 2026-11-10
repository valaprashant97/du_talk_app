import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../data/enums/ai_provider.dart';
import '../controllers/onboarding_controller.dart';

class Step3AiProvider extends GetView<OnboardingController> {
  const Step3AiProvider({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight > 56 ? constraints.maxHeight - 56 : 0,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Center(
                      child: Column(
                        children: [
                          Text(
                            'Choose Your AI Intelligence Provider',
                            style: AppTypography.brandTitle.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: primaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Select between local on-device inference via Ollama or high-performance cloud models via OpenRouter.',
                            textAlign: TextAlign.center,
                            style: AppTypography.cardSubtitle.copyWith(
                              fontSize: 12.5,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),

                    AppSpacing.h24,

                    // 2 Selectable Provider Cards
                    Obx(() {
                      final active = controller.selectedAiProvider.value;

                      return LayoutBuilder(
                        builder: (context, cardConstraints) {
                          final isNarrow = cardConstraints.maxWidth < 560;

                          final ollamaCard = _ProviderOptionCard(
                            title: 'Ollama',
                            subtitle: 'Local On-Device AI',
                            description:
                                'Free, private, and runs directly on your machine. No API key required.',
                            icon: Icons.computer_rounded,
                            isSelected: active == AiProvider.ollama,
                            isDark: isDark,
                            onTap: () => controller.setProvider(AiProvider.ollama),
                          );

                          final openRouterCard = _ProviderOptionCard(
                            title: 'OpenRouter',
                            subtitle: 'Cloud LLM Aggregator',
                            description:
                                'Access top-tier models (Llama 3.3, Claude, GPT-4o, DeepSeek) with an API key.',
                            icon: Icons.cloud_outlined,
                            isSelected: active == AiProvider.openRouter,
                            isDark: isDark,
                            onTap: () => controller.setProvider(AiProvider.openRouter),
                          );

                          if (isNarrow) {
                            return Column(
                              children: [
                                ollamaCard,
                                AppSpacing.h16,
                                openRouterCard,
                              ],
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

          AppSpacing.h24,

          // Active Provider Configuration Container
          Obx(() {
            final isOllama =
                controller.selectedAiProvider.value == AiProvider.ollama;

            return Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isOllama
                            ? Icons.tune_rounded
                            : Icons.vpn_key_outlined,
                        size: 18,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.primary,
                      ),
                      AppSpacing.w8,
                      Text(
                        isOllama
                            ? 'Ollama Configuration'
                            : 'OpenRouter Configuration',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: primaryTextColor,
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.h16,

                  if (isOllama) ...[
                    // Ollama Base URL
                    _buildFieldLabel(
                      'Ollama Base URL',
                      'Default is http://localhost:11434. Ensure Ollama service is active.',
                      isDark,
                    ),
                    const SizedBox(height: 6),
                    _buildTextInput(
                      context,
                      controller: controller.ollamaBaseUrlController,
                      hint: 'http://localhost:11434',
                      prefixIcon: Icons.link_rounded,
                      isDark: isDark,
                    ),
                  ] else ...[
                    // OpenRouter API Key
                    _buildFieldLabel(
                      'OpenRouter API Key',
                      'Starts with sk-or-v1-.... Never displayed in plain text or logged.',
                      isDark,
                    ),
                    const SizedBox(height: 6),
                    _buildTextInput(
                      context,
                      controller: controller.openRouterApiKeyController,
                      hint: 'sk-or-v1-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx',
                      prefixIcon: Icons.lock_outline_rounded,
                      obscureText: !controller.isOpenRouterKeyVisible.value,
                      isDark: isDark,
                      suffixIcon: IconButton(
                        icon: Icon(
                          controller.isOpenRouterKeyVisible.value
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ),
                        onPressed: controller.toggleOpenRouterKeyVisibility,
                        tooltip: 'Toggle key visibility',
                      ),
                    ),
                  ],

                  AppSpacing.h16,

                  // Test Connection Button
                  Row(
                    children: [
                      ElevatedButton(
                        onPressed: controller.isTestingAi.value
                            ? null
                            : () => controller.testAiConnection(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark
                              ? AppColors.darkActiveItemBg
                              : AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusSm),
                            side: BorderSide(
                              color: isDark
                                  ? AppColors.darkBorderSelected
                                  : AppColors.primary,
                            ),
                          ),
                        ),
                        child: controller.isTestingAi.value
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
                                    'Testing Connection...',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.wifi_tethering_rounded,
                                      size: 16),
                                  const SizedBox(width: 8),
                                  Text(
                                    isOllama
                                        ? 'Test Connection & Fetch Models'
                                        : 'Validate Key & Fetch Models',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),

                  // Status / Error Banners
                  if (controller.aiTestSuccess.value != null) ...[
                    AppSpacing.h16,
                    _buildConnectionBanner(
                      context,
                      isSuccess: controller.aiTestSuccess.value == true,
                      message: controller.aiTestSuccess.value == true
                          ? (controller.aiStatusMessage.value ??
                              'Connection successful!')
                          : (controller.aiErrorMessage.value ??
                              'Failed to connect.'),
                      isDark: isDark,
                      onRetry: () => controller.testAiConnection(),
                    ),
                  ],

                  // Real Model Dropdown (only shown when models are discovered)
                  if (controller.discoveredModels.isNotEmpty) ...[
                    AppSpacing.h20,
                    _buildFieldLabel(
                      'Select AI Model *',
                      'Populated from active ${controller.selectedAiProvider.value.displayName} response.',
                      isDark,
                    ),
                    const SizedBox(height: 6),

                    // Filter search input for long model lists (e.g. OpenRouter)
                    if (controller.discoveredModels.length > 5) ...[
                      TextField(
                        controller: controller.openRouterSearchController,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Filter models...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 16),
                          filled: true,
                          fillColor: isDark
                              ? AppColors.darkSurface
                              : AppColors.lightSurface,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusSm),
                            borderSide: BorderSide(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    _buildModelDropdown(context, isDark),
                  ],
                ],
              ),
            );
          }),

          AppSpacing.h16,

          // Helpful note about skipping
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurface.withValues(alpha: 0.5)
                  : AppColors.lightSurface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
                AppSpacing.w8,
                Expanded(
                  child: Text(
                    'Note: AI provider setup is optional right now. You can skip and configure it later in Settings, but speech sessions will require a connected model.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),

          AppSpacing.h24,

          // Bottom Step Actions: Back, Skip, Continue
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton.icon(
                onPressed: () => controller.goToPreviousStep(),
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: const Text('Back'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: secondaryTextColor,
                  side: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
              ),
              Row(
                children: [
                  TextButton(
                    onPressed: () => controller.skipAiStep(),
                    style: TextButton.styleFrom(
                      foregroundColor: secondaryTextColor,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    ),
                    child: const Text(
                      'Skip for Now',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  AppSpacing.w12,
                  ElevatedButton.icon(
                    onPressed: () => controller.goToNextStep(),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                    label: const Text('Continue to Review'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark
                          ? AppColors.darkActiveItemBg
                          : AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      side: BorderSide(
                        color: isDark
                            ? AppColors.darkBorderSelected
                            : AppColors.primary,
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  ),
),
);
      },
    );
  }

  Widget _buildFieldLabel(String label, String helper, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        Text(
          helper,
          style: TextStyle(
            fontSize: 11,
            color: isDark
                ? AppColors.darkTextMuted
                : AppColors.lightTextMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildTextInput(
    BuildContext context, {
    required TextEditingController controller,
    required String hint,
    required IconData prefixIcon,
    required bool isDark,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fillBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return TextField(
      controller: controller,
      obscureText: obscureText,
      style: TextStyle(fontSize: 13, color: textColor),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: TextStyle(
          fontSize: 12.5,
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
        ),
        prefixIcon: Icon(prefixIcon,
            size: 16,
            color:
                isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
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
          borderSide: BorderSide(
            color: isDark ? AppColors.darkBorderSelected : AppColors.primary,
            width: 1.5,
          ),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _buildConnectionBanner(
    BuildContext context, {
    required bool isSuccess,
    required String message,
    required bool isDark,
    required VoidCallback onRetry,
  }) {
    final bannerBg = isSuccess
        ? Colors.green.withValues(alpha: isDark ? 0.15 : 0.08)
        : Colors.red.withValues(alpha: isDark ? 0.15 : 0.08);
    final bannerBorder = isSuccess
        ? Colors.green.withValues(alpha: 0.3)
        : Colors.red.withValues(alpha: 0.3);
    final contentColor = isSuccess ? Colors.green : Colors.red;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bannerBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: bannerBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 18,
            color: contentColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: contentColor,
              ),
            ),
          ),
          if (!isSuccess) ...[
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 14),
              label: const Text('Retry', style: TextStyle(fontSize: 12)),
              style: TextButton.styleFrom(
                foregroundColor: contentColor,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModelDropdown(BuildContext context, bool isDark) {
    final filtered = controller.filteredModels;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fillBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    if (filtered.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fillBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          'No models matching "${controller.modelSearchQuery.value}"',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
        ),
      );
    }

    final currentVal = controller.selectedModel.value;
    final hasVal = currentVal != null && filtered.contains(currentVal);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: fillBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: hasVal ? currentVal : filtered.first,
          dropdownColor:
              isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
          items: filtered.map((m) {
            return DropdownMenuItem<String>(
              value: m,
              child: Text(
                m,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              controller.selectedModel.value = val;
            }
          },
        ),
      ),
    );
  }
}

class _ProviderOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _ProviderOptionCard({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final unselectedBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final unselectedBorder =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final selectedBg =
        isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg;
    final selectedBorder =
        isDark ? AppColors.darkBorderSelected : AppColors.primary;

    final titleColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final descColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isSelected ? selectedBg : unselectedBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: isSelected ? selectedBorder : unselectedBorder,
              width: isSelected ? 1.5 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: (isDark ? Colors.black : AppColors.primary)
                          .withValues(alpha: isDark ? 0.3 : 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.primary)
                          : (isDark ? AppColors.darkSurface : Colors.white),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      border: Border.all(
                        color: isSelected ? selectedBorder : unselectedBorder,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      size: 20,
                      color: isSelected
                          ? (isDark ? AppColors.darkBackground : Colors.white)
                          : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.primary),
                    ),
                  ),
                  if (isSelected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: isDark
                          ? AppColors.darkBorderSelected
                          : AppColors.primary,
                    ),
                ],
              ),
              AppSpacing.h12,
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                  letterSpacing: -0.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: descColor,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
