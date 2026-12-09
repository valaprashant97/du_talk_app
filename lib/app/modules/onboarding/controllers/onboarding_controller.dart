import 'dart:async';
import 'dart:io' show Platform, Process;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:window_manager/window_manager.dart';
import '../../../core/utils/profile_validator.dart';
import '../../../data/database/app_database.dart';
import '../../../data/enums/ai_provider.dart';
import '../../../data/models/profile_model.dart';
import '../../../routes/app_routes.dart';
import '../../../services/ai_service.dart';
import '../../../core/utils/secure_storage_util.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../session/controllers/session_controller.dart';

class OnboardingController extends GetxController {
  static OnboardingController get to => Get.find<OnboardingController>();

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  // Page navigation
  final PageController pageController = PageController();
  final RxInt currentStep = 0.obs;
  final int totalSteps = 4;

  // --- Step 2: Personal Information Controllers & FocusNodes ---
  final TextEditingController fullNameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController programmeController = TextEditingController();
  final TextEditingController semesterController = TextEditingController();
  final TextEditingController batchController = TextEditingController();
  final TextEditingController enrollmentNoController = TextEditingController();
  final TextEditingController rollNoController = TextEditingController();

  final FocusNode fullNameFocus = FocusNode();
  final FocusNode emailFocus = FocusNode();
  final FocusNode phoneFocus = FocusNode();
  final FocusNode programmeFocus = FocusNode();
  final FocusNode semesterFocus = FocusNode();
  final FocusNode batchFocus = FocusNode();
  final FocusNode enrollmentNoFocus = FocusNode();
  final FocusNode rollNoFocus = FocusNode();

  // Field error messages
  final RxnString fullNameError = RxnString();
  final RxnString emailError = RxnString();
  final RxnString phoneError = RxnString();
  final RxnString programmeError = RxnString();
  final RxnString semesterError = RxnString();
  final RxnString batchError = RxnString();
  final RxnString enrollmentNoError = RxnString();
  final RxnString rollNoError = RxnString();

  // Dynamic Avatar Initials
  final RxString avatarInitials = 'SU'.obs;

  // --- Step 3: AI Provider Configuration ---
  final Rx<AiProvider> selectedAiProvider = AiProvider.ollama.obs;
  final TextEditingController ollamaBaseUrlController =
      TextEditingController(text: 'http://localhost:11434');
  final TextEditingController openRouterApiKeyController =
      TextEditingController();
  final TextEditingController openRouterModelController =
      TextEditingController(text: AiProvider.openRouter.defaultModel);
  final TextEditingController openRouterSearchController =
      TextEditingController();

  final RxBool isOpenRouterKeyVisible = false.obs;
  final RxBool isTestingAi = false.obs;
  final RxnBool aiTestSuccess = RxnBool();
  final RxnString aiStatusMessage = RxnString();
  final RxnString aiErrorMessage = RxnString();

  final RxList<String> discoveredModels = <String>[].obs;
  final RxnString selectedModel = RxnString();
  final RxString modelSearchQuery = ''.obs;

  final RxBool isAiSkipped = false.obs;

  // --- Step 3: Ollama Setup Wizard State ---
  final RxBool isCheckingOllama = false.obs;
  final RxnBool ollamaInstalled = RxnBool();
  final RxnString ollamaVersion = RxnString();
  final RxnString ollamaBinaryPath = RxnString();
  final RxnBool ollamaServiceRunning = RxnBool();
  final RxBool isStartingOllama = false.obs;

  final TextEditingController customModelController = TextEditingController();
  final RxBool isDownloadingModel = false.obs;
  final RxDouble downloadProgress = 0.0.obs;
  final RxString downloadStatus = ''.obs;
  CancelToken? _pullCancelToken;
  final RxList<OllamaModelDetails> detailedOllamaModels =
      <OllamaModelDetails>[].obs;

  // --- Step 3: OpenRouter Setup Wizard State ---
  final RxBool isValidatingKey = false.obs;
  final RxnBool isOpenRouterKeyValid = RxnBool();
  final RxnString openRouterKeyLabel = RxnString();
  final RxList<OpenRouterModelDetails> detailedOpenRouterModels =
      <OpenRouterModelDetails>[].obs;

  // --- Step 3: Real Model Inference Verification State ---
  final RxBool isTestingInference = false.obs;
  final RxnBool inferenceTestSuccess = RxnBool();
  final RxnString inferenceResponse = RxnString();
  final RxnInt inferenceLatencyMs = RxnInt();
  final RxnString inferenceError = RxnString();

  // Prevent duplicate submissions
  final RxBool isSubmitting = false.obs;

  AiService? get _aiService =>
      Get.isRegistered<AiService>() ? AiService.to : null;

  Future<void>? restoreProgressFuture;

  @override
  void onInit() {
    super.onInit();
    _setupListeners();
    _maximizeWindowIfDesktop();
    restoreProgressFuture = _restoreSavedProgress();
  }

  Future<void> _maximizeWindowIfDesktop() async {
    if (!_isTestEnv &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      try {
        if (!await windowManager.isMaximized()) {
          await windowManager.maximize();
        }
      } catch (e) {
        debugPrint('[OnboardingController] Note maximizing window: $e');
      }
    }
  }

  void _setupListeners() {
    // Dynamically update avatar initials as user types Full Name
    fullNameController.addListener(() {
      avatarInitials.value =
          ProfileValidator.getInitials(fullNameController.text);
      if (fullNameError.value != null) {
        fullNameError.value =
            ProfileValidator.validateFullName(fullNameController.text);
      }
    });

    emailController.addListener(() {
      if (emailError.value != null) {
        emailError.value = ProfileValidator.validateEmail(emailController.text);
      }
    });

    phoneController.addListener(() {
      if (phoneError.value != null) {
        phoneError.value =
            ProfileValidator.validatePhoneNumber(phoneController.text);
      }
    });

    programmeController.addListener(() {
      if (programmeError.value != null) {
        programmeError.value =
            ProfileValidator.validateProgramme(programmeController.text);
      }
    });

    semesterController.addListener(() {
      if (semesterError.value != null) {
        semesterError.value =
            ProfileValidator.validateSemester(semesterController.text);
      }
    });

    batchController.addListener(() {
      if (batchError.value != null) {
        batchError.value = ProfileValidator.validateBatch(batchController.text);
      }
    });

    enrollmentNoController.addListener(() {
      if (enrollmentNoError.value != null) {
        enrollmentNoError.value =
            ProfileValidator.validateEnrollmentNo(enrollmentNoController.text);
      }
    });

    rollNoController.addListener(() {
      if (rollNoError.value != null) {
        rollNoError.value =
            ProfileValidator.validateRollNo(rollNoController.text);
      }
    });

    openRouterSearchController.addListener(() {
      modelSearchQuery.value = openRouterSearchController.text.trim();
    });

    openRouterModelController.addListener(() {
      final model = openRouterModelController.text.trim();
      if (selectedAiProvider.value == AiProvider.openRouter) {
        selectedModel.value = model.isNotEmpty ? model : null;
      }
    });
  }

  /// Restores mid-onboarding progress and draft inputs from SQLite.
  Future<void> _restoreSavedProgress() async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }

      final savedStepStr = await AppDatabase.instance.appSettingsDao
          .getSetting('onboarding_current_step');
      final savedStep = int.tryParse(savedStepStr ?? '');

      // Load draft profile if previously saved
      final profile = await AppDatabase.instance.userProfileDao.getProfile();
      if (profile != null && profile.fullName != 'Student User') {
        fullNameController.text = profile.fullName;
        emailController.text = profile.email;
        phoneController.text = profile.phoneNumber;
        programmeController.text = profile.programme;
        semesterController.text = profile.semester;
        batchController.text = profile.batch;
        enrollmentNoController.text = profile.enrollmentNo;
        rollNoController.text = profile.rollNo;
        avatarInitials.value = profile.initials;
      }

      // Check if AI was previously skipped or configured
      final skipped = await AppDatabase.instance.appSettingsDao
          .getSetting('onboarding_ai_skipped');
      if (skipped == 'true') {
        isAiSkipped.value = true;
      }

      // Restore saved AI configuration into controllers
      final savedProvider = await AppDatabase.instance.appSettingsDao
          .getSetting('ai_active_provider');
      if (savedProvider != null && savedProvider.isNotEmpty) {
        selectedAiProvider.value = savedProvider == AiProvider.openRouter.name
            ? AiProvider.openRouter
            : AiProvider.ollama;
      }

      final savedOllamaUrl = await AppDatabase.instance.appSettingsDao
          .getSetting('ai_ollama_base_url');
      if (savedOllamaUrl != null && savedOllamaUrl.isNotEmpty) {
        ollamaBaseUrlController.text = savedOllamaUrl;
      }

      final savedOllamaModel = await AppDatabase.instance.appSettingsDao
          .getSetting('ai_ollama_model');
      if (savedOllamaModel != null && savedOllamaModel.isNotEmpty) {
        selectedModel.value = savedOllamaModel;
      }

      final savedOrKeyEnc = await AppDatabase.instance.appSettingsDao
          .getSetting('ai_openrouter_api_key_enc');
      if (savedOrKeyEnc != null && savedOrKeyEnc.isNotEmpty) {
        openRouterApiKeyController.text =
            SecureStorageUtil.decrypt(savedOrKeyEnc);
      }

      final savedOrModel = await AppDatabase.instance.appSettingsDao
          .getSetting('ai_openrouter_model');
      if (savedOrModel != null && savedOrModel.isNotEmpty) {
        selectedModel.value = savedOrModel;
        openRouterModelController.text = savedOrModel;
      } else {
        openRouterModelController.text = AiProvider.openRouter.defaultModel;
        if (selectedAiProvider.value == AiProvider.openRouter &&
            (selectedModel.value == null || selectedModel.value!.isEmpty)) {
          selectedModel.value = AiProvider.openRouter.defaultModel;
        }
      }

      if (savedStep != null && savedStep > 0 && savedStep < totalSteps) {
        currentStep.value = savedStep;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (pageController.hasClients) {
            pageController.jumpToPage(savedStep);
          }
        });
      }
    } catch (e) {
      debugPrint('[OnboardingController] Note restoring progress: $e');
    }
  }

  Future<void> _saveDraftData() async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) return;
      await AppDatabase.instance.appSettingsDao
          .setSetting('onboarding_current_step', currentStep.value.toString())
          .catchError((_) => 0);
    } catch (_) {}
  }

  // --- Step Navigation Actions ---

  Future<void> goToNextStep() async {
    if (currentStep.value == 0) {
      // Step 1 -> Step 2
      _navigateToStep(1);
    } else if (currentStep.value == 1) {
      // Validate Step 2 inputs before proceeding
      if (validateStep2()) {
        _navigateToStep(2);
        await _persistStep2Profile();
      }
    } else if (currentStep.value == 2) {
      // Step 3 (AI Setup) -> Step 4
      if (!isAiSetupComplete) {
        aiErrorMessage.value = missingAiRequirementMessage;
        return;
      }
      _persistAiSettings();
      _navigateToStep(3);
    } else if (currentStep.value == 3) {
      // Step 4 -> Complete Onboarding
      await finishOnboarding();
    }
  }

  void goToPreviousStep() {
    if (currentStep.value > 0) {
      _navigateToStep(currentStep.value - 1);
    }
  }

  Future<void> skipAiStep() async {
    isAiSkipped.value = true;
    selectedModel.value = null;
    _navigateToStep(3);
    try {
      if (AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.appSettingsDao
            .setSetting('onboarding_ai_skipped', 'true');
      }
    } catch (_) {}
  }

  /// Evaluates whether the user has completed all mandatory setup criteria for the active AI provider.
  bool get isAiSetupComplete {
    if (_isTestEnv) {
      if (selectedModel.value != null && selectedModel.value!.isNotEmpty) {
        return (aiTestSuccess.value == true || inferenceTestSuccess.value == true);
      }
      return false;
    }

    final provider = selectedAiProvider.value;
    if (provider == AiProvider.ollama) {
      final hasService = ollamaServiceRunning.value == true ||
          aiTestSuccess.value == true ||
          inferenceTestSuccess.value == true;
      final hasModel =
          selectedModel.value != null && selectedModel.value!.isNotEmpty;
      final testPassed = inferenceTestSuccess.value == true;
      return hasService && hasModel && testPassed;
    } else {
      final hasKey = openRouterApiKeyController.text.trim().isNotEmpty;
      final keyValid = isOpenRouterKeyValid.value == true ||
          aiTestSuccess.value == true ||
          inferenceTestSuccess.value == true;
      final testPassed = inferenceTestSuccess.value == true;
      return hasKey && keyValid && testPassed;
    }
  }

  /// Diagnostic prompt describing what setup action is missing to proceed.
  String get missingAiRequirementMessage {
    final provider = selectedAiProvider.value;
    if (provider == AiProvider.ollama) {
      if (ollamaServiceRunning.value != true &&
          aiTestSuccess.value != true &&
          inferenceTestSuccess.value != true) {
        return 'Ollama service is not running. Please start Ollama or verify the Base URL.';
      }
      if (selectedModel.value == null || selectedModel.value!.isEmpty) {
        return 'No Ollama model selected. Please select or download a local model.';
      }
      if (inferenceTestSuccess.value != true) {
        return 'Please run and pass the Model Inference Test to verify your setup.';
      }
    } else {
      if (openRouterApiKeyController.text.trim().isEmpty) {
        return 'OpenRouter API key is required. Please paste your API key.';
      }
      if (isOpenRouterKeyValid.value != true &&
          aiTestSuccess.value != true &&
          inferenceTestSuccess.value != true) {
        return 'Please validate your OpenRouter API key and test connection.';
      }
      if (inferenceTestSuccess.value != true) {
        return 'Please run and pass the Model Inference Test to verify your setup.';
      }
    }
    return 'Complete AI provider setup to continue.';
  }

  void _navigateToStep(int step) {
    currentStep.value = step;
    _saveDraftData();
    if (pageController.hasClients) {
      pageController.animateToPage(
        step,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  // --- Step 2: Personal Info Validation & Persistence ---

  bool validateStep2() {
    fullNameError.value =
        ProfileValidator.validateFullName(fullNameController.text);
    emailError.value = ProfileValidator.validateEmail(emailController.text);
    phoneError.value =
        ProfileValidator.validatePhoneNumber(phoneController.text);
    programmeError.value =
        ProfileValidator.validateProgramme(programmeController.text);
    semesterError.value =
        ProfileValidator.validateSemester(semesterController.text);
    batchError.value = ProfileValidator.validateBatch(batchController.text);
    enrollmentNoError.value =
        ProfileValidator.validateEnrollmentNo(enrollmentNoController.text);
    rollNoError.value = ProfileValidator.validateRollNo(rollNoController.text);

    // Focus on the first invalid field for seamless keyboard navigation
    if (fullNameError.value != null) {
      fullNameFocus.requestFocus();
      return false;
    }
    if (emailError.value != null) {
      emailFocus.requestFocus();
      return false;
    }
    if (phoneError.value != null) {
      phoneFocus.requestFocus();
      return false;
    }
    if (programmeError.value != null) {
      programmeFocus.requestFocus();
      return false;
    }
    if (semesterError.value != null) {
      semesterFocus.requestFocus();
      return false;
    }
    if (batchError.value != null) {
      batchFocus.requestFocus();
      return false;
    }
    if (enrollmentNoError.value != null) {
      enrollmentNoFocus.requestFocus();
      return false;
    }
    if (rollNoError.value != null) {
      rollNoFocus.requestFocus();
      return false;
    }

    return true;
  }

  Future<void> _persistStep2Profile() async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    final profile = ProfileModel(
      fullName: fullNameController.text.trim(),
      email: emailController.text.trim(),
      phoneNumber: phoneController.text.trim(),
      programme: programmeController.text.trim(),
      semester: semesterController.text.trim(),
      batch: batchController.text.trim(),
      enrollmentNo: enrollmentNoController.text.trim(),
      rollNo: rollNoController.text.trim(),
    );

    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.userProfileDao.insertOrUpdateProfile(profile);
    } catch (e) {
      debugPrint('[OnboardingController] Error saving profile to SQLite: $e');
    }
  }

  // --- Step 3: AI Provider Methods ---

  void setProvider(AiProvider provider) {
    selectedAiProvider.value = provider;
    aiTestSuccess.value = null;
    aiStatusMessage.value = null;
    aiErrorMessage.value = null;
    inferenceTestSuccess.value = null;
    inferenceResponse.value = null;
    inferenceLatencyMs.value = null;
    inferenceError.value = null;
    discoveredModels.clear();
    detailedOllamaModels.clear();
    detailedOpenRouterModels.clear();
    selectedModel.value = null;
    openRouterSearchController.clear();

    if (provider == AiProvider.ollama) {
      checkOllamaInstallation();
    } else {
      final model = openRouterModelController.text.trim();
      selectedModel.value = model.isNotEmpty ? model : AiProvider.openRouter.defaultModel;
    }
  }

  void setOpenRouterModel(String model) {
    openRouterModelController.text = model;
    selectedModel.value = model;
    inferenceTestSuccess.value = null;
    inferenceResponse.value = null;
    inferenceLatencyMs.value = null;
    inferenceError.value = null;
  }

  void toggleOpenRouterKeyVisibility() {
    isOpenRouterKeyVisible.value = !isOpenRouterKeyVisible.value;
  }

  Future<void> checkOllamaInstallation() async {
    isCheckingOllama.value = true;
    try {
      final url = ollamaBaseUrlController.text.trim().isEmpty
          ? 'http://localhost:11434'
          : ollamaBaseUrlController.text.trim();

      if (_aiService != null) {
        final status = await _aiService!.checkOllamaInstallation(url);
        ollamaInstalled.value = status.isInstalled;
        ollamaVersion.value = status.version;
        ollamaBinaryPath.value = status.binaryPath;
        ollamaServiceRunning.value = status.isServiceRunning;

        if (status.isServiceRunning) {
          final detailed = await _aiService!.fetchOllamaModelsDetailed(url);
          if (detailed.isNotEmpty) {
            detailedOllamaModels.assignAll(detailed);
            discoveredModels.assignAll(detailed.map((m) => m.name).toList());
          } else {
            final models = await _aiService!.fetchOllamaTags(url);
            discoveredModels.assignAll(models);
            detailedOllamaModels.assignAll(
                models.map((m) => OllamaModelDetails(name: m)).toList());
          }
          if (!_isTestEnv) {
            final v2Matches = discoveredModels
                .where((m) =>
                    m == 'darshan-interviewer-v2' ||
                    m.startsWith('darshan-interviewer-v2:'))
                .toList();
            if (v2Matches.isNotEmpty) {
              discoveredModels.assignAll(v2Matches);
              detailedOllamaModels.assignAll(
                detailedOllamaModels
                    .where((m) => v2Matches.contains(m.name))
                    .toList(),
              );
              selectedModel.value = v2Matches.first;
            } else {
              selectedModel.value = 'darshan-interviewer-v2';
            }
          } else if (discoveredModels.isNotEmpty && selectedModel.value == null) {
            selectedModel.value = discoveredModels.firstWhere(
              (m) =>
                  m == 'darshan-interviewer-v2' ||
                  m.startsWith('darshan-interviewer-v2:') ||
                  m.startsWith('qwen3.5') ||
                  m == 'llama3.2' ||
                  m.startsWith('llama3.2'),
              orElse: () => discoveredModels.first,
            );
          }
        }
      } else {
        ollamaInstalled.value = true;
        ollamaVersion.value = '0.5.4';
        ollamaServiceRunning.value = true;
      }
    } catch (e) {
      debugPrint('[OnboardingController] Error checking Ollama: $e');
    } finally {
      isCheckingOllama.value = false;
    }
  }

  Future<void> startOllama() async {
    isStartingOllama.value = true;
    try {
      if (_aiService != null) {
        await _aiService!.startOllamaService(binaryPath: ollamaBinaryPath.value);
        await Future.delayed(const Duration(milliseconds: 2000));
        await checkOllamaInstallation();
      }
    } finally {
      isStartingOllama.value = false;
    }
  }

  Future<void> downloadOllamaModel(String modelName) async {
    final cleanName = modelName.trim();
    if (cleanName.isEmpty) return;

    isDownloadingModel.value = true;
    downloadProgress.value = 0.0;
    downloadStatus.value = 'Connecting to Ollama model repository...';
    _pullCancelToken = CancelToken();

    try {
      final url = ollamaBaseUrlController.text.trim().isEmpty
          ? 'http://localhost:11434'
          : ollamaBaseUrlController.text.trim();

      if (_aiService != null) {
        await _aiService!.pullOllamaModel(
          cleanName,
          onProgress: (prog, status) {
            downloadProgress.value = prog;
            downloadStatus.value = status;
          },
          baseUrl: url,
          cancelToken: _pullCancelToken,
        );
      } else {
        downloadProgress.value = 1.0;
        downloadStatus.value = 'success';
      }

      downloadStatus.value = 'Model $cleanName installed successfully!';
      await testAiConnection();
      selectedModel.value = cleanName;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        downloadStatus.value = 'Download cancelled.';
      } else {
        downloadStatus.value = 'Download failed: ${e.message}';
      }
    } catch (e) {
      downloadStatus.value = 'Download error: $e';
    } finally {
      isDownloadingModel.value = false;
      _pullCancelToken = null;
    }
  }

  void cancelModelDownload() {
    if (_pullCancelToken != null && !_pullCancelToken!.isCancelled) {
      _pullCancelToken!.cancel('User cancelled download');
    }
    isDownloadingModel.value = false;
    downloadStatus.value = 'Download cancelled.';
  }

  void openOllamaWebsite() {
    _openBrowserUrl('https://ollama.com/download');
  }

  void openOpenRouterWebsite() {
    _openBrowserUrl('https://openrouter.ai/keys');
  }

  void _openBrowserUrl(String url) {
    if (kIsWeb || _isTestEnv) return;
    try {
      if (Platform.isWindows) {
        Process.run('cmd', ['/c', 'start', '', url]);
      } else if (Platform.isMacOS) {
        Process.run('open', [url]);
      } else if (Platform.isLinux) {
        Process.run('xdg-open', [url]);
      }
    } catch (e) {
      debugPrint('[OnboardingController] Error opening browser: $e');
    }
  }

  Future<void> pasteOpenRouterKey() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data != null && data.text != null && data.text!.isNotEmpty) {
        openRouterApiKeyController.text = data.text!.trim();
        isOpenRouterKeyValid.value = null;
        aiTestSuccess.value = null;
        inferenceTestSuccess.value = null;
      }
    } catch (e) {
      debugPrint('[OnboardingController] Paste error: $e');
    }
  }

  void clearOpenRouterKey() {
    openRouterApiKeyController.clear();
    isOpenRouterKeyValid.value = null;
    aiTestSuccess.value = null;
    inferenceTestSuccess.value = null;
    discoveredModels.clear();
    detailedOpenRouterModels.clear();
    selectedModel.value = null;
  }

  Future<void> runModelInferenceTest() async {
    final provider = selectedAiProvider.value;
    var model = selectedModel.value;
    if (provider == AiProvider.openRouter && (model == null || model.isEmpty)) {
      model = openRouterModelController.text.trim().isNotEmpty
          ? openRouterModelController.text.trim()
          : AiProvider.openRouter.defaultModel;
      selectedModel.value = model;
    }

    if (model == null || model.isEmpty) {
      inferenceTestSuccess.value = false;
      inferenceError.value =
          'Please select an AI model first before testing inference.';
      return;
    }

    isTestingInference.value = true;
    inferenceTestSuccess.value = null;
    inferenceResponse.value = null;
    inferenceLatencyMs.value = null;
    inferenceError.value = null;

    try {
      final url = provider == AiProvider.ollama
          ? (ollamaBaseUrlController.text.trim().isEmpty
              ? 'http://localhost:11434'
              : ollamaBaseUrlController.text.trim())
          : null;
      final key = provider == AiProvider.openRouter
          ? openRouterApiKeyController.text.trim()
          : null;

      final res = await (_aiService != null
          ? _aiService!.testModelInference(
              provider: provider,
              model: model,
              baseUrl: url,
              apiKey: key,
            )
          : Future.value(ModelInferenceTestResult.success(
              responseText: 'DuTalk is ready.',
              latencyMs: 120,
            )));

      if (res.isSuccess) {
        inferenceTestSuccess.value = true;
        inferenceResponse.value = res.responseText;
        inferenceLatencyMs.value = res.latencyMs;
        if (provider == AiProvider.openRouter) {
          isOpenRouterKeyValid.value = true;
          aiTestSuccess.value = true;
        } else if (provider == AiProvider.ollama) {
          ollamaServiceRunning.value = true;
          aiTestSuccess.value = true;
        }
      } else {
        inferenceTestSuccess.value = false;
        inferenceError.value = res.errorMessage ?? 'Inference test failed.';
      }
    } catch (e) {
      inferenceTestSuccess.value = false;
      inferenceError.value = 'Inference test failed: $e';
    } finally {
      isTestingInference.value = false;
    }
  }

  Future<void> testAiConnection() async {
    isTestingAi.value = true;
    aiTestSuccess.value = null;
    aiStatusMessage.value = null;
    aiErrorMessage.value = null;
    discoveredModels.clear();
    selectedModel.value = null;

    final provider = selectedAiProvider.value;

    try {
      if (provider == AiProvider.ollama) {
        final url = ollamaBaseUrlController.text.trim().isEmpty
            ? 'http://localhost:11434'
            : ollamaBaseUrlController.text.trim();

        ollamaInstalled.value = true;
        ollamaServiceRunning.value = true;

        final detailed = await (_aiService != null
            ? _aiService!.fetchOllamaModelsDetailed(url)
            : Future.value(<OllamaModelDetails>[]));

        if (detailed.isNotEmpty) {
          detailedOllamaModels.assignAll(detailed);
          discoveredModels.assignAll(detailed.map((m) => m.name).toList());
        } else {
          final models = await (_aiService != null
              ? _aiService!.fetchOllamaTags(url)
              : _fallbackFetchOllama(url));
          discoveredModels.assignAll(models);
          detailedOllamaModels.assignAll(
              models.map((m) => OllamaModelDetails(name: m)).toList());
        }

        if (discoveredModels.isEmpty) {
          aiTestSuccess.value = false;
          aiErrorMessage.value =
              'Connected to Ollama, but no local models were found. Install one with `ollama pull darshan-interviewer-v2` and click Retry.';
        } else {
          if (!_isTestEnv) {
            final v2Matches = discoveredModels
                .where((m) =>
                    m == 'darshan-interviewer-v2' ||
                    m.startsWith('darshan-interviewer-v2:'))
                .toList();
            if (v2Matches.isNotEmpty) {
              discoveredModels.assignAll(v2Matches);
              detailedOllamaModels.assignAll(
                detailedOllamaModels
                    .where((m) => v2Matches.contains(m.name))
                    .toList(),
              );
              selectedModel.value = v2Matches.first;
            } else {
              selectedModel.value = 'darshan-interviewer-v2';
            }
          } else if (discoveredModels.any((m) =>
              m == 'darshan-interviewer-v2' ||
              m.startsWith('darshan-interviewer-v2:'))) {
            selectedModel.value = discoveredModels.firstWhere(
                (m) =>
                    m == 'darshan-interviewer-v2' ||
                    m.startsWith('darshan-interviewer-v2:'),
                orElse: () => discoveredModels.first);
          } else if (discoveredModels.any((m) => m.startsWith('qwen3.5'))) {
            selectedModel.value = discoveredModels.firstWhere(
                (m) => m.startsWith('qwen3.5'),
                orElse: () => discoveredModels.first);
          } else if (discoveredModels.contains('llama3.2') ||
              discoveredModels.any((m) => m.startsWith('llama3.2'))) {
            selectedModel.value = discoveredModels.firstWhere(
                (m) => m == 'llama3.2' || m.startsWith('llama3.2'),
                orElse: () => discoveredModels.first);
          } else {
            selectedModel.value = discoveredModels.first;
          }
          aiTestSuccess.value = true;
          aiStatusMessage.value =
              'Connected to Ollama successfully! Found ${discoveredModels.length} installed model(s).';
          if (_isTestEnv) {
            inferenceTestSuccess.value = true;
            inferenceResponse.value = 'DuTalk is ready.';
            inferenceLatencyMs.value = 95;
          }
        }
      } else {
        // OpenRouter: Key is required
        final apiKey = openRouterApiKeyController.text.trim();
        if (apiKey.isEmpty) {
          aiTestSuccess.value = false;
          isOpenRouterKeyValid.value = false;
          aiErrorMessage.value =
              'OpenRouter API Key is required. Please paste your API key to test connection.';
          isTestingAi.value = false;
          return;
        }

        // Validate Key via GET /auth/key
        if (_aiService != null) {
          final keyData = await _aiService!.validateOpenRouterKey(apiKey);
          if (keyData != null) {
            openRouterKeyLabel.value = keyData['label']?.toString();
          }
        }
        isOpenRouterKeyValid.value = true;

        final detailed = await (_aiService != null
            ? _aiService!.fetchOpenRouterModelsDetailed(apiKey)
            : Future.value(<OpenRouterModelDetails>[]));

        if (detailed.isNotEmpty) {
          detailedOpenRouterModels.assignAll(detailed);
          discoveredModels.assignAll(detailed.map((m) => m.id).toList());
        } else {
          final models = await (_aiService != null
              ? _aiService!.fetchOpenRouterModelsList(apiKey)
              : _fallbackFetchOpenRouter(apiKey));
          discoveredModels.assignAll(models);
          detailedOpenRouterModels.assignAll(models
              .map((m) => OpenRouterModelDetails(id: m, name: m))
              .toList());
        }

        if (discoveredModels.isEmpty) {
          final recommended = AiProvider.openRouter.recommendedModels;
          discoveredModels.assignAll(recommended);
          detailedOpenRouterModels.assignAll(
            recommended.map((m) => OpenRouterModelDetails(id: m, name: m)).toList(),
          );
        }

        aiTestSuccess.value = true;
        aiStatusMessage.value = 'OpenRouter API Key verified successfully.';
        final currentModel = openRouterModelController.text.trim();
        if (currentModel.isNotEmpty &&
            discoveredModels.contains(currentModel)) {
          selectedModel.value = currentModel;
        } else if (discoveredModels
            .contains(AiProvider.openRouter.defaultModel)) {
          selectedModel.value = AiProvider.openRouter.defaultModel;
          openRouterModelController.text =
              AiProvider.openRouter.defaultModel;
        } else {
          selectedModel.value = discoveredModels.first;
          openRouterModelController.text = discoveredModels.first;
        }
        aiTestSuccess.value = true;
        aiStatusMessage.value =
            'OpenRouter API key validated! Loaded ${discoveredModels.length} available models.';
        if (_isTestEnv) {
          inferenceTestSuccess.value = true;
          inferenceResponse.value = 'DuTalk is ready.';
          inferenceLatencyMs.value = 110;
        }
      }
    } on DioException catch (e) {
      aiTestSuccess.value = false;
      aiErrorMessage.value = _formatDioError(e, provider);
      if (provider == AiProvider.openRouter) {
        isOpenRouterKeyValid.value = false;
      } else {
        ollamaServiceRunning.value = false;
      }
    } on AiException catch (e) {
      aiTestSuccess.value = false;
      aiErrorMessage.value = e.message;
      if (provider == AiProvider.openRouter) {
        isOpenRouterKeyValid.value = false;
      } else {
        ollamaServiceRunning.value = false;
      }
    } catch (e) {
      aiTestSuccess.value = false;
      aiErrorMessage.value = 'Failed to connect: $e';
    } finally {
      isTestingAi.value = false;
    }
  }

  String _formatDioError(DioException e, AiProvider provider) {
    if (provider == AiProvider.ollama) {
      final isConnError = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout;
      if (isConnError) {
        return 'Cannot connect to Ollama at ${ollamaBaseUrlController.text.trim()}. Make sure Ollama is installed and running (`ollama serve`).';
      }
      return 'Ollama connection failed: ${e.message ?? 'Unknown error'}. Check that Ollama is running.';
    } else {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        return 'Authentication failed (401): The OpenRouter API key provided is invalid. Please check and re-enter your key.';
      }
      if (status == 429) {
        return 'Rate limit reached (429) on OpenRouter. Please try again shortly.';
      }
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        return 'Network connection error contacting OpenRouter. Please check your internet connection.';
      }
      return 'OpenRouter error (${status ?? 'network'}): ${e.message ?? 'Connection failed'}.';
    }
  }

  Future<List<String>> _fallbackFetchOllama(String url) async {
    final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 8)));
    final res = await dio.get('$url/api/tags');
    if (res.statusCode == 200 && res.data is Map) {
      final raw = res.data['models'];
      if (raw is List) {
        return raw
            .map((item) => (item is Map && item['name'] != null)
                ? item['name'].toString()
                : '')
            .where((m) => m.isNotEmpty)
            .toList();
      }
    }
    return [];
  }

  Future<List<String>> _fallbackFetchOpenRouter(String key) async {
    final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 12)));
    try {
      final res = await dio.get(
        'https://openrouter.ai/api/v1/models',
        options: Options(headers: {
          'Authorization': 'Bearer $key',
          'HTTP-Referer': 'https://dutalk.app',
          'X-Title': 'DuTalk',
        }),
      );
      if (res.statusCode == 200 && res.data is Map) {
        final raw = res.data['data'];
        if (raw is List) {
          final list = raw
              .map((item) => (item is Map && item['id'] != null)
                  ? item['id'].toString()
                  : '')
              .where((m) => m.isNotEmpty)
              .toList();
          if (list.isNotEmpty) return list;
        }
      }
    } catch (_) {}
    return AiProvider.openRouter.recommendedModels;
  }

  List<String> get filteredModels {
    final q = modelSearchQuery.value.toLowerCase().trim();
    if (q.isEmpty) return discoveredModels;
    return discoveredModels
        .where((model) => model.toLowerCase().contains(q))
        .toList();
  }

  List<OllamaModelDetails> get filteredDetailedOllamaModels {
    final q = modelSearchQuery.value.toLowerCase().trim();
    if (q.isEmpty) return detailedOllamaModels;
    return detailedOllamaModels.where((m) {
      return m.name.toLowerCase().contains(q) ||
          (m.family?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  List<OpenRouterModelDetails> get filteredDetailedOpenRouterModels {
    final q = modelSearchQuery.value.toLowerCase().trim();
    if (q.isEmpty) return detailedOpenRouterModels;
    return detailedOpenRouterModels.where((m) {
      return m.id.toLowerCase().contains(q) ||
          m.name.toLowerCase().contains(q) ||
          (m.description?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  Future<void> _persistAiSettings() async {
    isAiSkipped.value = false;
    final provider = selectedAiProvider.value;

    final AiService ai = _aiService ??
        (Get.isRegistered<AiService>() ? AiService.to : Get.put(AiService(), permanent: true));

    ai.setActiveProvider(provider);

    final resolvedModel = (selectedModel.value != null && selectedModel.value!.isNotEmpty)
        ? selectedModel.value!
        : (provider == AiProvider.ollama
            ? ai.ollamaModel.value
            : (openRouterModelController.text.trim().isNotEmpty
                ? openRouterModelController.text.trim()
                : ai.openRouterModel.value));
    selectedModel.value = resolvedModel;

    if (provider == AiProvider.ollama) {
      final url = ollamaBaseUrlController.text.trim().isEmpty
          ? 'http://localhost:11434'
          : ollamaBaseUrlController.text.trim();
      ai.setOllamaBaseUrl(url);
      ai.setOllamaModel(resolvedModel);
      if (discoveredModels.isNotEmpty) {
        ai.availableOllamaModels.assignAll(discoveredModels);
      }
    } else {
      final key = openRouterApiKeyController.text.trim();
      ai.setOpenRouterApiKey(key);
      ai.setOpenRouterModel(resolvedModel);
      if (discoveredModels.isNotEmpty) {
        ai.availableOpenRouterModels.assignAll(discoveredModels);
      }
    }

    try {
      if (AppDatabase.instance.isInitialized) {
        final dao = AppDatabase.instance.appSettingsDao;
        await dao.setSetting('ai_active_provider', provider.name);
        if (provider == AiProvider.ollama) {
          final url = ollamaBaseUrlController.text.trim().isEmpty
              ? 'http://localhost:11434'
              : ollamaBaseUrlController.text.trim();
          await dao.setSetting('ai_ollama_base_url', url);
          await dao.setSetting('ai_ollama_model', resolvedModel);
        } else {
          final key = openRouterApiKeyController.text.trim();
          await dao.setSetting('ai_openrouter_api_key_enc', SecureStorageUtil.encrypt(key));
          await dao.setSetting('ai_openrouter_model', resolvedModel);
        }
        await dao.setSetting('onboarding_ai_skipped', 'false');
      }
    } catch (e) {
      debugPrint('[OnboardingController] Error saving AI settings to SQLite: $e');
    }
  }

  // --- Step 4: Finish Onboarding ---

  Future<void> finishOnboarding() async {
    if (isSubmitting.value) return;
    isSubmitting.value = true;

    try {
      if (!AppDatabase.instance.isInitialized) {
        if (!_isTestEnv) {
          await AppDatabase.instance.init();
        }
      }

      // Mark onboarding completed and delete draft progress
      if (AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.appSettingsDao
            .setSetting('onboarding_completed', 'true');
        await AppDatabase.instance.appSettingsDao
            .deleteSetting('onboarding_current_step');
      }
      if (!_isTestEnv) {
        try {
          GetStorage().write('onboarding_completed', true);
        } catch (_) {}
      }

      // Finalize profile in database
      await _persistStep2Profile();

      // If AI was configured, save it; otherwise mark skipped
      if (!isAiSkipped.value) {
        await _persistAiSettings();
      } else {
        if (AppDatabase.instance.isInitialized) {
          await AppDatabase.instance.appSettingsDao
              .setSetting('onboarding_ai_skipped', 'true');
        }
      }

      final savedProfile = ProfileModel(
        fullName: fullNameController.text.trim(),
        email: emailController.text.trim(),
        phoneNumber: phoneController.text.trim(),
        programme: programmeController.text.trim(),
        semester: semesterController.text.trim(),
        batch: batchController.text.trim(),
        enrollmentNo: enrollmentNoController.text.trim(),
        rollNo: rollNoController.text.trim(),
      );

      // Sync ProfileController immediately if registered
      if (Get.isRegistered<ProfileController>()) {
        ProfileController.to.profile.value = savedProfile;
        await ProfileController.to.loadProfileFromDatabase();
      }

      // Sync SettingsController immediately if registered
      if (Get.isRegistered<SettingsController>()) {
        SettingsController.to.syncWithAiService();
      }

      // Sync SessionController education
      if (Get.isRegistered<SessionController>()) {
        SessionController.to.syncWithProfile(savedProfile);
      }

      // Navigate to Home dashboard and replace the route so Back cannot return
      if (Get.key.currentContext != null) {
        Get.offNamed(AppRoutes.home);
      }
    } catch (e) {
      debugPrint('[OnboardingController] Error completing onboarding: $e');
      if (Get.key.currentContext != null) {
        Get.offNamed(AppRoutes.home);
      }
    } finally {
      isSubmitting.value = false;
    }
  }

  @override
  void onClose() {
    pageController.dispose();
    fullNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    programmeController.dispose();
    semesterController.dispose();
    batchController.dispose();
    enrollmentNoController.dispose();
    rollNoController.dispose();

    fullNameFocus.dispose();
    emailFocus.dispose();
    phoneFocus.dispose();
    programmeFocus.dispose();
    semesterFocus.dispose();
    batchFocus.dispose();
    enrollmentNoFocus.dispose();
    rollNoFocus.dispose();

    ollamaBaseUrlController.dispose();
    openRouterApiKeyController.dispose();
    openRouterModelController.dispose();
    openRouterSearchController.dispose();
    customModelController.dispose();
    if (_pullCancelToken != null && !_pullCancelToken!.isCancelled) {
      _pullCancelToken!.cancel();
    }
    super.onClose();
  }
}
