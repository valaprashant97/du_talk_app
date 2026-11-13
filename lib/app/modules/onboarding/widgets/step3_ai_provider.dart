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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  constraints.maxHeight > 48 ? constraints.maxHeight - 48 : 0,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Section Header
                    Center(
                      child: Column(
                        children: [
                          Text(
                            'Choose Your AI Intelligence Provider',
                            style: AppTypography.brandTitle.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: primaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 620),
                            child: Text(
                              'DuTalk requires a connected intelligence engine to power real-time spoken conversations and mock interviews. Configure local offline inference with Ollama or access cloud models via OpenRouter.',
                              textAlign: TextAlign.center,
                              style: AppTypography.cardSubtitle.copyWith(
                                fontSize: 13,
                                color: secondaryTextColor,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    AppSpacing.h24,

                    // 1. High-Performance Provider Cards (Ollama vs OpenRouter)
                    Obx(() {
                      final active = controller.selectedAiProvider.value;

                      return LayoutBuilder(
                        builder: (context, cardConstraints) {
                          final isNarrow = cardConstraints.maxWidth < 620;

                          final ollamaCard = _ProviderOptionCard(
                            title: 'Ollama',
                            subtitle: 'Local On-Device AI',
                            tag: 'Private & Offline',
                            tagColor: Colors.teal,
                            description:
                                'Runs directly on your computer hardware. Completely private, offline, and zero API costs.',
                            icon: Icons.computer_rounded,
                            isSelected: active == AiProvider.ollama,
                            isDark: isDark,
                            onTap: () =>
                                controller.setProvider(AiProvider.ollama),
                          );

                          final openRouterCard = _ProviderOptionCard(
                            title: 'OpenRouter',
                            subtitle: 'Cloud LLM Aggregator',
                            tag: 'Cloud High Performance',
                            tagColor: Colors.deepPurple,
                            description:
                                'Access 200+ frontier models (Claude 3.5, Llama 3.3, GPT-4o, DeepSeek) with an API key.',
                            icon: Icons.cloud_outlined,
                            isSelected: active == AiProvider.openRouter,
                            isDark: isDark,
                            onTap: () =>
                                controller.setProvider(AiProvider.openRouter),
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

                          return IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: ollamaCard),
                                AppSpacing.w16,
                                Expanded(child: openRouterCard),
                              ],
                            ),
                          );
                        },
                      );
                    }),

                    AppSpacing.h24,

                    // 2. Dynamic Guided Sub-Wizard Content
                    Obx(() {
                      final provider = controller.selectedAiProvider.value;

                      return AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: provider == AiProvider.ollama
                            ? _OllamaGuidedWizard(
                                key: const ValueKey('ollama_wizard'),
                                isDark: isDark,
                                primaryTextColor: primaryTextColor,
                                secondaryTextColor: secondaryTextColor,
                              )
                            : _OpenRouterGuidedWizard(
                                key: const ValueKey('openrouter_wizard'),
                                isDark: isDark,
                                primaryTextColor: primaryTextColor,
                                secondaryTextColor: secondaryTextColor,
                              ),
                      );
                    }),

                    const SizedBox(height: 28),

                    // 3. Strict Bottom Navigation Bar (No Skip for Now)
                    Obx(() {
                      final isComplete = controller.isAiSetupComplete;

                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkCard
                              : AppColors.lightCard,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Back Button
                            OutlinedButton.icon(
                              onPressed: () => controller.goToPreviousStep(),
                              icon: const Icon(Icons.arrow_back_rounded,
                                  size: 16),
                              label: const Text('Back'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: secondaryTextColor,
                                side: BorderSide(
                                  color: isDark
                                      ? AppColors.darkBorder
                                      : AppColors.lightBorder,
                                ),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusSm),
                                ),
                              ),
                            ),

                            const Spacer(),

                            // Strictly Guarded Continue Button
                            Tooltip(
                              message: isComplete
                                  ? 'All AI setup requirements verified. Proceed to final review.'
                                  : controller.missingAiRequirementMessage,
                              child: ElevatedButton.icon(
                                onPressed: isComplete
                                    ? () => controller.goToNextStep()
                                    : null,
                                icon: const Icon(Icons.arrow_forward_rounded,
                                    size: 16),
                                label: const Text('Continue to Review'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isDark
                                      ? AppColors.darkActiveItemBg
                                      : AppColors.primary,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: isDark
                                      ? Colors.white.withValues(alpha: 0.06)
                                      : Colors.black.withValues(alpha: 0.06),
                                  disabledForegroundColor: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                  elevation: isComplete ? 2 : 0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusSm),
                                    side: BorderSide(
                                      color: isComplete
                                          ? (isDark
                                              ? AppColors.darkBorderSelected
                                              : AppColors.primary)
                                          : Colors.transparent,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ============================================================================
// OLLAMA GUIDED WIZARD
// ============================================================================

class _OllamaGuidedWizard extends GetView<OnboardingController> {
  final bool isDark;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  const _OllamaGuidedWizard({
    super.key,
    required this.isDark,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  @override
  Widget build(BuildContext context) {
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
          // Step 1: Detect Ollama Installation & Service Status
          _buildWizardStepHeader(
            stepNumber: '1',
            title: 'Check Ollama Installation & Service',
            subtitle:
                'DuTalk automatically inspects your Windows environment for Ollama.',
            isDark: isDark,
          ),
          AppSpacing.h12,
          _buildInstallationStatusCard(context),

          AppSpacing.h24,
          const Divider(height: 1),
          AppSpacing.h20,

          // Step 2: Base URL Configuration
          _buildWizardStepHeader(
            stepNumber: '2',
            title: 'Configure Ollama Service Endpoint',
            subtitle:
                'Ollama listens locally at port 11434. Edit only if using a custom port or remote host.',
            isDark: isDark,
          ),
          AppSpacing.h12,
          Row(
            children: [
              Expanded(
                child: _buildTextInput(
                  context,
                  controller: controller.ollamaBaseUrlController,
                  hint: 'http://localhost:11434',
                  prefixIcon: Icons.dns_outlined,
                  isDark: isDark,
                ),
              ),
              AppSpacing.w12,
              OutlinedButton.icon(
                onPressed: controller.isTestingAi.value
                    ? null
                    : () => controller.testAiConnection(),
                icon: controller.isTestingAi.value
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Test & Fetch'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.primary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  side: BorderSide(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
              ),
            ],
          ),

          AppSpacing.h24,
          const Divider(height: 1),
          AppSpacing.h20,

          // Step 3: Model Download & Installed Models
          _buildWizardStepHeader(
            stepNumber: '3',
            title: 'Download & Manage AI Models',
            subtitle: 'Recommended Conversational Models for DuTalk:',
            isDark: isDark,
          ),
          AppSpacing.h12,
          _buildModelDownloadSection(context),

          AppSpacing.h24,
          const Divider(height: 1),
          AppSpacing.h20,

          // Step 4: Model Selection
          _buildWizardStepHeader(
            stepNumber: '4',
            title: 'Select Active Model',
            subtitle:
                'Choose which installed local model DuTalk will use for speech sessions.',
            isDark: isDark,
          ),
          AppSpacing.h12,
          _buildOllamaModelDropdown(context),

          AppSpacing.h24,
          const Divider(height: 1),
          AppSpacing.h20,

          // Step 5: Real Inference Test
          _buildWizardStepHeader(
            stepNumber: '5',
            title: 'Test Live Model Inference',
            subtitle:
                'Executes a real test query to verify model execution latency and response quality.',
            isDark: isDark,
          ),
          AppSpacing.h12,
          _buildInferenceTestSection(context),

          // Step 6: Setup Summary Banner
          if (controller.isAiSetupComplete) ...[
            AppSpacing.h20,
            _buildSetupSummaryBanner(
              providerName: 'Ollama (Local AI)',
              details: [
                'Endpoint: ${controller.ollamaBaseUrlController.text.trim()}',
                'Selected Model: ${controller.selectedModel.value ?? ""}',
                'Inference: Verified (${controller.inferenceLatencyMs.value ?? 0}ms)',
                'Privacy: 100% On-Device & Offline',
              ],
              isDark: isDark,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInstallationStatusCard(BuildContext context) {
    return Obx(() {
      final isChecking = controller.isCheckingOllama.value;
      final isInstalled = controller.ollamaInstalled.value == true;
      final isRunning = controller.ollamaServiceRunning.value == true;
      final version = controller.ollamaVersion.value;
      final binaryPath = controller.ollamaBinaryPath.value;

      final cardBg = isDark
          ? AppColors.darkSurface
          : AppColors.lightSurface;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

      if (isChecking) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(color: borderColor),
          ),
          child: const Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Checking for Ollama installation on your system...',
                  style: TextStyle(fontSize: 12.5)),
            ],
          ),
        );
      }

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(
            color: isInstalled && isRunning
                ? Colors.green.withValues(alpha: 0.3)
                : borderColor,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isInstalled
                      ? Icons.check_circle_rounded
                      : Icons.warning_amber_rounded,
                  size: 20,
                  color: isInstalled ? Colors.green : Colors.amber,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isInstalled
                        ? 'Ollama Detected ${version != null ? "(v$version)" : ""}'
                        : 'Ollama is not installed or not found on PATH',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: primaryTextColor,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isRunning
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isRunning ? Colors.green : Colors.red,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isRunning ? 'Service Active' : 'Service Stopped',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isRunning ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (binaryPath != null && binaryPath.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Location: $binaryPath',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: 'monospace',
                  color: secondaryTextColor,
                ),
              ),
            ],
            if (!isInstalled) ...[
              const SizedBox(height: 12),
              Text(
                'To use local AI models on your PC, download and install the official Windows version of Ollama. It is free and open-source.',
                style: TextStyle(fontSize: 12, color: secondaryTextColor),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => controller.openOllamaWebsite(),
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: const Text('Download Ollama (ollama.com)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark
                          ? AppColors.darkActiveItemBg
                          : AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => controller.checkOllamaInstallation(),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Verify Installation'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primaryTextColor,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (!isRunning) ...[
              const SizedBox(height: 12),
              Text(
                'Ollama is installed, but the background service is not running. Click below to start it or run `ollama serve` in PowerShell.',
                style: TextStyle(fontSize: 12, color: secondaryTextColor),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: controller.isStartingOllama.value
                        ? null
                        : () => controller.startOllama(),
                    icon: controller.isStartingOllama.value
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.play_arrow_rounded, size: 16),
                    label: const Text('Start Ollama Service'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => controller.checkOllamaInstallation(),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Check Status'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primaryTextColor,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildModelDownloadSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Quick-pick chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _QuickDownloadChip(
              tier: 'Low-end PC',
              name: 'Qwen3.5 4B',
              modelTag: 'qwen3.5:4b',
              tag: '3.3 GB • Fast',
              tierColor: Colors.teal,
              isDark: isDark,
              onTap: () => controller.downloadOllamaModel('qwen3.5:4b'),
            ),
            _QuickDownloadChip(
              tier: 'Mid-range PC',
              name: 'Qwen3.5 9B',
              modelTag: 'qwen3.5:9b',
              tag: '6.6 GB • Balanced',
              tierColor: Colors.blue,
              isDark: isDark,
              onTap: () => controller.downloadOllamaModel('qwen3.5:9b'),
            ),
            _QuickDownloadChip(
              tier: 'High-end PC',
              name: 'Qwen3.5 27B',
              modelTag: 'qwen3.5:27b',
              tag: '17 GB • Powerful',
              tierColor: Colors.purple,
              isDark: isDark,
              onTap: () => controller.downloadOllamaModel('qwen3.5:27b'),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Custom Model Download Input
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller.customModelController,
                style: TextStyle(fontSize: 12.5, color: primaryTextColor),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Enter model tag (e.g. qwen3.5:4b, llama3.2, deepseek-r1)...',
                  hintStyle: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                  ),
                  prefixIcon:
                      const Icon(Icons.file_download_outlined, size: 16),
                  filled: true,
                  fillColor:
                      isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    borderSide: BorderSide(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: () {
                final text = controller.customModelController.text.trim();
                if (text.isNotEmpty) {
                  controller.downloadOllamaModel(text);
                }
              },
              icon: const Icon(Icons.download_rounded, size: 16),
              label: const Text('Download'),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark
                    ? AppColors.darkActiveItemBg
                    : AppColors.primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
              ),
            ),
          ],
        ),

        // Download Progress / Status Bar
        Obx(() {
          if (!controller.isDownloadingModel.value &&
              controller.downloadStatus.value.isEmpty) {
            return const SizedBox.shrink();
          }

          final isDownloading = controller.isDownloadingModel.value;
          final progress = controller.downloadProgress.value;
          final status = controller.downloadStatus.value;

          return Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: primaryTextColor,
                      ),
                    ),
                    if (isDownloading)
                      Text(
                        '${(progress * 100).toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.teal,
                        ),
                      ),
                  ],
                ),
                if (isDownloading) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress > 0 ? progress : null,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => controller.cancelModelDownload(),
                      icon: const Icon(Icons.cancel_outlined, size: 14),
                      label: const Text('Cancel Download',
                          style: TextStyle(fontSize: 11)),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildOllamaModelDropdown(BuildContext context) {
    return Obx(() {
      final models = controller.discoveredModels;
      final selected = controller.selectedModel.value;

      if (models.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded,
                  size: 18, color: Colors.amber),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'No models detected in Ollama. Please click a recommended model above to download one.',
                  style: TextStyle(fontSize: 12.5, color: secondaryTextColor),
                ),
              ),
            ],
          ),
        );
      }

      final hasValid = selected != null && models.contains(selected);

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true,
            value: hasValid ? selected : models.first,
            dropdownColor:
                isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: secondaryTextColor,
            ),
            items: models.map((m) {
              final detailed = controller.detailedOllamaModels
                  .firstWhereOrNull((d) => d.name == m);
              final label = detailed?.summaryLabel ?? m;

              return DropdownMenuItem<String>(
                value: m,
                child: Row(
                  children: [
                    const Icon(Icons.memory_rounded, size: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: primaryTextColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null) {
                controller.selectedModel.value = val;
                controller.inferenceTestSuccess.value = null;
              }
            },
          ),
        ),
      );
    });
  }

  Widget _buildInferenceTestSection(BuildContext context) {
    return Obx(() {
      final isTesting = controller.isTestingInference.value;
      final isSuccess = controller.inferenceTestSuccess.value == true;
      final isFailure = controller.inferenceTestSuccess.value == false;
      final response = controller.inferenceResponse.value;
      final latency = controller.inferenceLatencyMs.value;
      final error = controller.inferenceError.value;
      final hasModel = controller.selectedModel.value != null;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: (!hasModel || isTesting)
                    ? null
                    : () => controller.runModelInferenceTest(),
                icon: isTesting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.bolt_rounded, size: 16),
                label: Text(isTesting
                    ? 'Running Inference Test...'
                    : 'Test Model Inference'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark
                      ? AppColors.darkActiveItemBg
                      : AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.black.withValues(alpha: 0.05),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Sends a fast verification prompt to ensure model responds.',
                  style: TextStyle(fontSize: 12, color: secondaryTextColor),
                ),
              ),
            ],
          ),

          if (isSuccess && response != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      size: 18, color: Colors.green),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Inference Test Passed!',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.green,
                              ),
                            ),
                            if (latency != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '⚡ ${latency}ms latency',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.green,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Response: "$response"',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (isFailure && error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 18, color: Colors.red),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      error,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => controller.runModelInferenceTest(),
                    icon: const Icon(Icons.refresh_rounded, size: 14),
                    label: const Text('Retry', style: TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }
}

// ============================================================================
// OPENROUTER GUIDED WIZARD
// ============================================================================

class _OpenRouterGuidedWizard extends GetView<OnboardingController> {
  final bool isDark;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  const _OpenRouterGuidedWizard({
    super.key,
    required this.isDark,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  @override
  Widget build(BuildContext context) {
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
          // Step 1: OpenRouter Account & API Key Guide
          _buildWizardStepHeader(
            stepNumber: '1',
            title: 'Create an OpenRouter Account & Get API Key',
            subtitle:
                'OpenRouter allows accessing models like Llama 3.3, Claude 3.5, GPT-4o, and DeepSeek via one unified API key.',
            isDark: isDark,
          ),
          AppSpacing.h12,
          _buildAccountInstructionsCard(context),

          AppSpacing.h24,
          const Divider(height: 1),
          AppSpacing.h20,

          // Step 2: Configure API Key & Model Name
          _buildWizardStepHeader(
            stepNumber: '2',
            title: 'Configure API Key & Model Name',
            subtitle:
                'Both OpenRouter API key and model identifier are required.',
            isDark: isDark,
          ),
          AppSpacing.h12,
          _buildApiKeyAndModelInputs(context),

          AppSpacing.h24,
          const Divider(height: 1),
          AppSpacing.h20,

          // Step 3: Browse Model Catalog (Optional)
          _buildWizardStepHeader(
            stepNumber: '3',
            title: 'Browse Model Catalog (Optional)',
            subtitle:
                'Filter and select from live models fetched via your OpenRouter account.',
            isDark: isDark,
          ),
          AppSpacing.h12,
          _buildOpenRouterModelSelector(context),

          AppSpacing.h24,
          const Divider(height: 1),
          AppSpacing.h20,

          // Step 4: Test Selected Model Inference
          _buildWizardStepHeader(
            stepNumber: '4',
            title: 'Test Live Cloud Inference',
            subtitle:
                'Sends a test completion request to verify that your OpenRouter account has credits and model access.',
            isDark: isDark,
          ),
          AppSpacing.h12,
          _buildOpenRouterInferenceTestSection(context),

          // Step 5: Setup Summary Banner
          if (controller.isAiSetupComplete) ...[
            AppSpacing.h20,
            _buildSetupSummaryBanner(
              providerName: 'OpenRouter (Cloud AI)',
              details: [
                'API Key: ${_maskKey(controller.openRouterApiKeyController.text.trim())}',
                'Selected Model: ${controller.openRouterModelController.text.trim()}',
                'Inference: Verified (${controller.inferenceLatencyMs.value ?? 0}ms)',
                'Status: Cloud Connected',
              ],
              isDark: isDark,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAccountInstructionsCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.key_outlined, size: 18, color: Colors.deepPurple),
              const SizedBox(width: 8),
              Text(
                'How to get an OpenRouter API key:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: primaryTextColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildInstructionBullet(
              '1.', 'Visit the official OpenRouter website.'),
          _buildInstructionBullet('2.',
              'Sign in with your Google, GitHub, or email account.'),
          _buildInstructionBullet(
              '3.', 'Navigate to the "Keys" section and click "Create Key".'),
          _buildInstructionBullet('4.',
              'Copy the newly generated key (starts with sk-or-v1-).'),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: () => controller.openOpenRouterWebsite(),
            icon: const Icon(Icons.open_in_new_rounded, size: 15),
            label: const Text('Open OpenRouter Keys Page (openrouter.ai/keys)'),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark
                  ? AppColors.darkActiveItemBg
                  : AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionBullet(String number, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 20,
            child: Text(
              number,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: secondaryTextColor,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, color: secondaryTextColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApiKeyAndModelInputs(BuildContext context) {
    return Obx(() {
      final isObscure = !controller.isOpenRouterKeyVisible.value;
      final key = controller.openRouterApiKeyController.text.trim();
      final hasKey = key.isNotEmpty;
      final isValidPrefix = key.startsWith('sk-or-v1-');

      return LayoutBuilder(
        builder: (context, inputConstraints) {
          final isNarrow = inputConstraints.maxWidth < 600;

          final apiKeyField = TextField(
            controller: controller.openRouterApiKeyController,
            obscureText: isObscure,
            style: TextStyle(fontSize: 13, color: primaryTextColor),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'sk-or-v1-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx',
              hintStyle: TextStyle(
                fontSize: 12.5,
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 16),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      isObscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                      color: secondaryTextColor,
                    ),
                    onPressed: controller.toggleOpenRouterKeyVisibility,
                    tooltip: isObscure ? 'Show Key' : 'Hide Key',
                  ),
                  if (hasKey)
                    IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () => controller.clearOpenRouterKey(),
                      tooltip: 'Clear Key',
                    ),
                ],
              ),
              filled: true,
              fillColor:
                  isDark ? AppColors.darkSurface : AppColors.lightSurface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
            ),
          );

          final pasteButton = OutlinedButton.icon(
            onPressed: () => controller.pasteOpenRouterKey(),
            icon: const Icon(Icons.paste_rounded, size: 16),
            label: const Text('Paste'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryTextColor,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              side: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
          );

          final validateButton = ElevatedButton.icon(
            onPressed: (!hasKey || controller.isTestingAi.value)
                ? null
                : () => controller.testAiConnection(),
            icon: controller.isTestingAi.value
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.wifi_tethering_rounded, size: 16),
            label: const Text('Validate & Fetch'),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  isDark ? AppColors.darkActiveItemBg : AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
          );

          final modelField = TextField(
            controller: controller.openRouterModelController,
            style: TextStyle(fontSize: 13, color: primaryTextColor),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'e.g. meta-llama/llama-3.3-70b-instruct',
              hintStyle: TextStyle(
                fontSize: 12.5,
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
              prefixIcon: const Icon(Icons.psychology_outlined, size: 16),
              suffixIcon: controller.openRouterModelController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        controller.openRouterModelController.clear();
                        controller.selectedModel.value = null;
                      },
                      tooltip: 'Clear Model',
                    )
                  : null,
              filled: true,
              fillColor:
                  isDark ? AppColors.darkSurface : AppColors.lightSurface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // API Key Field Label
              Text(
                'OpenRouter API Key *',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: primaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              if (isNarrow) ...[
                apiKeyField,
                const SizedBox(height: 8),
                Row(
                  children: [
                    pasteButton,
                    const SizedBox(width: 8),
                    Expanded(child: validateButton),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(child: apiKeyField),
                    const SizedBox(width: 8),
                    pasteButton,
                    const SizedBox(width: 8),
                    validateButton,
                  ],
                ),
              ],
              if (hasKey && !isValidPrefix) ...[
                const SizedBox(height: 6),
                const Text(
                  '⚠️ Notice: OpenRouter keys usually start with "sk-or-v1-". Please verify your key.',
                  style: TextStyle(fontSize: 11, color: Colors.amber),
                ),
              ],

              AppSpacing.h16,

              // Model Name Field Label
              Text(
                'Model Name *',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: primaryTextColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Required. Enter model identifier (e.g. meta-llama/llama-3.3-70b-instruct) or select from below.',
                style: TextStyle(fontSize: 11, color: secondaryTextColor),
              ),
              const SizedBox(height: 6),
              modelField,

              const SizedBox(height: 10),

              // Quick-Pick Recommended Cloud Models
              Text(
                'Recommended Cloud Models:',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: secondaryTextColor,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _OpenRouterQuickPickChip(
                    modelId: 'meta-llama/llama-3.3-70b-instruct',
                    label: 'Llama 3.3 70B',
                    tag: 'Recommended',
                    tagColor: Colors.blue,
                    isDark: isDark,
                    isSelected: controller.openRouterModelController.text.trim() ==
                        'meta-llama/llama-3.3-70b-instruct',
                    onTap: () => controller.setOpenRouterModel(
                        'meta-llama/llama-3.3-70b-instruct'),
                  ),
                  _OpenRouterQuickPickChip(
                    modelId: 'deepseek/deepseek-chat',
                    label: 'DeepSeek V3',
                    tag: 'SOTA Smart',
                    tagColor: Colors.purple,
                    isDark: isDark,
                    isSelected: controller.openRouterModelController.text.trim() ==
                        'deepseek/deepseek-chat',
                    onTap: () => controller.setOpenRouterModel(
                        'deepseek/deepseek-chat'),
                  ),
                  _OpenRouterQuickPickChip(
                    modelId: 'google/gemini-2.0-flash-001',
                    label: 'Gemini 2.0 Flash',
                    tag: 'Ultra Fast',
                    tagColor: Colors.teal,
                    isDark: isDark,
                    isSelected: controller.openRouterModelController.text.trim() ==
                        'google/gemini-2.0-flash-001',
                    onTap: () => controller.setOpenRouterModel(
                        'google/gemini-2.0-flash-001'),
                  ),
                  _OpenRouterQuickPickChip(
                    modelId: 'openai/gpt-4o-mini',
                    label: 'GPT-4o Mini',
                    tag: 'Balanced',
                    tagColor: Colors.indigo,
                    isDark: isDark,
                    isSelected: controller.openRouterModelController.text.trim() ==
                        'openai/gpt-4o-mini',
                    onTap: () => controller.setOpenRouterModel(
                        'openai/gpt-4o-mini'),
                  ),
                  _OpenRouterQuickPickChip(
                    modelId: 'meta-llama/llama-3.1-8b-instruct:free',
                    label: 'Llama 3.1 8B Free',
                    tag: 'Free Tier',
                    tagColor: Colors.green,
                    isDark: isDark,
                    isSelected: controller.openRouterModelController.text.trim() ==
                        'meta-llama/llama-3.1-8b-instruct:free',
                    onTap: () => controller.setOpenRouterModel(
                        'meta-llama/llama-3.1-8b-instruct:free'),
                  ),
                ],
              ),
            ],
          );
        },
      );
    });
  }

  Widget _buildOpenRouterModelSelector(BuildContext context) {
    return Obx(() {
      final models = controller.discoveredModels;

      if (models.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded,
                  size: 18, color: Colors.blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Configured model: ${controller.openRouterModelController.text.isNotEmpty ? controller.openRouterModelController.text : "meta-llama/llama-3.3-70b-instruct"}. Optionally click "Validate & Fetch" above to browse all 300+ models from OpenRouter.',
                  style: TextStyle(fontSize: 12.5, color: secondaryTextColor),
                ),
              ),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search & Filter Box
          TextField(
            controller: controller.openRouterSearchController,
            style: TextStyle(fontSize: 12.5, color: primaryTextColor),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Filter models by name (e.g. llama, claude, deepseek, free)...',
              hintStyle: TextStyle(
                fontSize: 12,
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
              prefixIcon: const Icon(Icons.search_rounded, size: 16),
              filled: true,
              fillColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Dropdown with filtered models
          _buildDropdownMenu(context),
        ],
      );
    });
  }

  Widget _buildDropdownMenu(BuildContext context) {
    final filtered = controller.filteredModels;
    final selected = controller.selectedModel.value;

    if (filtered.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Text(
          'No models matching "${controller.modelSearchQuery.value}"',
          style: TextStyle(fontSize: 12, color: secondaryTextColor),
        ),
      );
    }

    final hasValid = selected != null && filtered.contains(selected);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: hasValid ? selected : filtered.first,
          dropdownColor:
              isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: secondaryTextColor,
          ),
          items: filtered.map((m) {
            final detailed = controller.detailedOpenRouterModels
                .firstWhereOrNull((d) => d.id == m);
            final ctx = detailed?.formattedContext ?? '';
            final pricing = detailed?.formattedPricing ?? '';

            return DropdownMenuItem<String>(
              value: m,
              child: Row(
                children: [
                  const Icon(Icons.psychology_outlined, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      m,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: primaryTextColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (ctx.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        ctx,
                        style: TextStyle(
                            fontSize: 10.5, color: secondaryTextColor),
                      ),
                    ),
                  ],
                  if (pricing.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: pricing == 'Free'
                            ? Colors.green.withValues(alpha: 0.15)
                            : Colors.blue.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        pricing,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color:
                              pricing == 'Free' ? Colors.green : Colors.blue,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              controller.setOpenRouterModel(val);
            }
          },
        ),
      ),
    );
  }

  Widget _buildOpenRouterInferenceTestSection(BuildContext context) {
    return Obx(() {
      final isTesting = controller.isTestingInference.value;
      final isSuccess = controller.inferenceTestSuccess.value == true;
      final isFailure = controller.inferenceTestSuccess.value == false;
      final response = controller.inferenceResponse.value;
      final latency = controller.inferenceLatencyMs.value;
      final error = controller.inferenceError.value;
      final hasModel = controller.selectedModel.value != null;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: (!hasModel || isTesting)
                    ? null
                    : () => controller.runModelInferenceTest(),
                icon: isTesting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.bolt_rounded, size: 16),
                label: Text(isTesting
                    ? 'Testing Model Inference...'
                    : 'Test Selected Model'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark
                      ? AppColors.darkActiveItemBg
                      : AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.black.withValues(alpha: 0.05),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Sends a fast verification query to test live model output.',
                  style: TextStyle(fontSize: 12, color: secondaryTextColor),
                ),
              ),
            ],
          ),

          if (isSuccess && response != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      size: 18, color: Colors.green),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'OpenRouter Inference Verified!',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.green,
                              ),
                            ),
                            if (latency != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '⚡ ${latency}ms latency',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.green,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Response: "$response"',
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (isFailure && error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 18, color: Colors.red),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      error,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => controller.runModelInferenceTest(),
                    icon: const Icon(Icons.refresh_rounded, size: 14),
                    label: const Text('Retry', style: TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }

  static String _maskKey(String key) {
    if (key.length <= 12) return 'sk-or-v1-••••••••';
    return '${key.substring(0, 10)}••••••••${key.substring(key.length - 4)}';
  }
}

// ============================================================================
// SHARED WIDGET HELPERS
// ============================================================================

Widget _buildWizardStepHeader({
  required String stepNumber,
  required String title,
  required String subtitle,
  required bool isDark,
}) {
  final primaryTextColor =
      isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
  final secondaryTextColor =
      isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? AppColors.darkActiveItemBg : AppColors.primary,
          border: Border.all(
            color: isDark ? AppColors.darkBorderSelected : AppColors.primary,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          stepNumber,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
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
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: primaryTextColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: secondaryTextColor,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _buildSetupSummaryBanner({
  required String providerName,
  required List<String> details,
  required bool isDark,
}) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.green.withValues(alpha: isDark ? 0.12 : 0.06),
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.verified_rounded, size: 22, color: Colors.green),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Configuration Ready: $providerName',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.green,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: details.map((d) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check, size: 12, color: Colors.green),
                      const SizedBox(width: 4),
                      Text(
                        d,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _buildTextInput(
  BuildContext context, {
  required TextEditingController controller,
  required String hint,
  required IconData prefixIcon,
  required bool isDark,
}) {
  final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
  final fillBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
  final textColor =
      isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

  return TextField(
    controller: controller,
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
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
  );
}

class _QuickDownloadChip extends StatelessWidget {
  final String tier;
  final String name;
  final String modelTag;
  final String tag;
  final Color tierColor;
  final bool isDark;
  final VoidCallback onTap;

  const _QuickDownloadChip({
    required this.tier,
    required this.name,
    required this.modelTag,
    required this.tag,
    required this.tierColor,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Download $name ($modelTag) via Ollama',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  tier,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: tierColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                name,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 6),
              Text(
                tag,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String tag;
  final Color tagColor;
  final String description;
  final IconData icon;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _ProviderOptionCard({
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.tagColor,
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
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 144),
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
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: tagColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: tagColor,
                      ),
                    ),
                  ),
                ],
              ),
              AppSpacing.h12,
              Row(
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(width: 8),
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
                ],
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

class _OpenRouterQuickPickChip extends StatelessWidget {
  final String modelId;
  final String label;
  final String tag;
  final Color tagColor;
  final bool isDark;
  final bool isSelected;
  final VoidCallback onTap;

  const _OpenRouterQuickPickChip({
    required this.modelId,
    required this.label,
    required this.tag,
    required this.tagColor,
    required this.isDark,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Select $label ($modelId)',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark
                    ? tagColor.withValues(alpha: 0.2)
                    : tagColor.withValues(alpha: 0.12))
                : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(
              color: isSelected
                  ? tagColor
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: tagColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: tagColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? tagColor : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
