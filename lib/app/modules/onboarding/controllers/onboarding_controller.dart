import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/utils/profile_validator.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../data/database/app_database.dart';
import '../../../data/enums/ai_provider.dart';
import '../../../data/models/profile_model.dart';
import '../../../routes/app_routes.dart';
import '../../../services/ai_service.dart';
import '../../../services/whisper_stt_service.dart';
import '../../profile/controllers/profile_controller.dart';

/// Persisted onboarding setting keys stored in SQLite `app_settings`.
abstract class OnboardingStorageKeys {
  OnboardingStorageKeys._();

  static const String completed = 'onboarding_completed';
  static const String currentStep = 'onboarding_step';
  static const String aiVerified = 'onboarding_ai_verified';
}

class OnboardingController extends GetxController {
  static OnboardingController get to => Get.find<OnboardingController>();

  static const int totalSteps = 3;
  static const int stepProfile = 0;
  static const int stepAiProvider = 1;
  static const int stepVoiceRecognition = 2;

  // --- Step Navigation State ---
  final RxInt currentStep = stepProfile.obs;
  final RxBool isInitializing = true.obs;
  final RxBool isSavingProfile = false.obs;
  final RxBool isFinishing = false.obs;

  // --- Step 1: Student Profile Form ---
  final GlobalKey<FormState> profileFormKey = GlobalKey<FormState>();
  final Rx<AutovalidateMode> profileAutovalidateMode =
      AutovalidateMode.disabled.obs;

  final TextEditingController firstNameCtrl = TextEditingController();
  final TextEditingController lastNameCtrl = TextEditingController();
  final TextEditingController semesterCtrl = TextEditingController();
  final TextEditingController programmeCtrl = TextEditingController();
  final TextEditingController batchCtrl = TextEditingController();
  final TextEditingController enrollmentCtrl = TextEditingController();
  final TextEditingController rollCtrl = TextEditingController();
  final TextEditingController emailCtrl = TextEditingController();

  // --- Step 2: AI Provider State ---
  AiService? get aiService =>
      Get.isRegistered<AiService>() ? AiService.to : null;

  final Rx<AiProvider> activeAiProvider = AiProvider.ollama.obs;
  final RxBool isOpenRouterKeyVisible = false.obs;
  final RxBool isAiConnectionVerified = false.obs;
  final RxBool isTestingConnection = false.obs;
  final RxBool isFetchingOllamaModels = false.obs;
  final RxBool isOllamaRunning = false.obs;
  final RxBool hasCheckedOllama = false.obs;
  final RxList<String> availableOllamaModels = <String>[].obs;
  final RxnString aiStatusMessage = RxnString();
  final RxnBool aiStatusIsSuccess = RxnBool();
  final RxnString ollamaModelsError = RxnString();

  final TextEditingController ollamaBaseUrlCtrl = TextEditingController();
  final TextEditingController ollamaModelCtrl = TextEditingController();
  final TextEditingController openRouterApiKeyCtrl = TextEditingController();
  final TextEditingController openRouterModelCtrl = TextEditingController();

  // --- Step 3: Voice Recognition (Whisper STT) State ---
  WhisperSttService? get sttService =>
      Get.isRegistered<WhisperSttService>() ? WhisperSttService.to : null;

  final Rx<WhisperSttModel> selectedWhisperModel = WhisperSttModel.baseEn.obs;
  final RxMap<WhisperSttModel, bool> downloadedWhisperModels =
      <WhisperSttModel, bool>{
    for (final m in WhisperSttModel.values) m: false,
  }.obs;
  final RxBool isWhisperModelReady = false.obs;
  final RxBool isWhisperModelLoading = false.obs;
  final RxBool isWhisperModelDownloading = false.obs;
  final RxDouble whisperDownloadProgress = 0.0.obs;
  final RxString whisperStatusMessage = ''.obs;
  final RxnString whisperErrorMessage = RxnString();

  Worker? _sttWorker;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  bool get canGoBack => currentStep.value > stepProfile;

  bool get canGoNextFromAi => isAiConnectionVerified.value && !isTestingConnection.value;

  bool get canFinish =>
      isWhisperModelReady.value &&
      !isWhisperModelDownloading.value &&
      !isWhisperModelLoading.value &&
      !isFinishing.value;

  @override
  void onInit() {
    super.onInit();
    _initSttSync();
    _loadInitialState();
  }

  void _initSttSync() {
    final stt = sttService;
    if (stt == null) return;
    _syncFromSttService(stt);
    _sttWorker = everAll([
      stt.selectedModel,
      stt.downloadedModels,
      stt.isModelReady,
      stt.isLoadingModel,
      stt.isDownloadingModel,
      stt.downloadProgress,
      stt.statusMessage,
      stt.errorMessage,
    ], (_) => _syncFromSttService(stt));
  }

  void _syncFromSttService(WhisperSttService stt) {
    selectedWhisperModel.value = stt.selectedModel.value;
    downloadedWhisperModels.assignAll(stt.downloadedModels);
    isWhisperModelReady.value = stt.isModelReady.value;
    isWhisperModelLoading.value = stt.isLoadingModel.value;
    isWhisperModelDownloading.value = stt.isDownloadingModel.value;
    whisperDownloadProgress.value = stt.downloadProgress.value;
    whisperStatusMessage.value = stt.statusMessage.value;
    whisperErrorMessage.value = stt.errorMessage.value;
  }

  String _nonPlaceholder(String value, List<String> placeholders) {
    final trimmed = value.trim();
    final lower = trimmed.toLowerCase();
    if (placeholders.any((p) => p.toLowerCase() == lower)) return '';
    return trimmed;
  }

  void _populateProfileFields(ProfileModel profile) {
    final isDefaultName =
        profile.firstName.trim().toLowerCase() == 'student' &&
            profile.lastName.trim().toLowerCase() == 'user';
    firstNameCtrl.text = isDefaultName ? '' : profile.firstName.trim();
    lastNameCtrl.text = isDefaultName ? '' : profile.lastName.trim();
    semesterCtrl.text = _nonPlaceholder(profile.semester, const ['-']);
    programmeCtrl.text =
        _nonPlaceholder(profile.programme, const ['Not Specified']);
    batchCtrl.text = _nonPlaceholder(profile.batch, const ['-']);
    enrollmentCtrl.text =
        _nonPlaceholder(profile.enrollmentNo, const ['Not Set']);
    rollCtrl.text = _nonPlaceholder(profile.rollNo, const ['-']);
    emailCtrl.text = profile.email.trim();
  }

  void _populateAiFieldsFromService() {
    final ai = aiService;
    if (ai == null) {
      ollamaBaseUrlCtrl.text = AiProvider.ollama.defaultBaseUrl;
      openRouterModelCtrl.text = AiProvider.openRouter.defaultModel;
      return;
    }
    activeAiProvider.value = ai.activeProvider.value;
    ollamaBaseUrlCtrl.text = ai.ollamaBaseUrl.value.isNotEmpty
        ? ai.ollamaBaseUrl.value
        : AiProvider.ollama.defaultBaseUrl;
    ollamaModelCtrl.text = ai.ollamaModel.value;
    openRouterApiKeyCtrl.text = ai.openRouterApiKey.value;
    openRouterModelCtrl.text = ai.openRouterModel.value.isNotEmpty
        ? ai.openRouterModel.value
        : AiProvider.openRouter.defaultModel;
    availableOllamaModels.assignAll(ai.availableOllamaModels);
  }

  Future<void> _loadInitialState() async {
    try {
      if (!_isTestEnv && !AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }

      ProfileModel? savedProfile;
      int savedStep = stepProfile;
      bool savedAiVerified = false;

      if (AppDatabase.instance.isInitialized) {
        savedProfile = await AppDatabase.instance.userProfileDao.getProfile();
        savedStep = await AppDatabase.instance.appSettingsDao.getInt(
              OnboardingStorageKeys.currentStep,
              defaultValue: stepProfile,
            ) ??
            stepProfile;
        savedAiVerified = await AppDatabase.instance.appSettingsDao.getBool(
              OnboardingStorageKeys.aiVerified,
              defaultValue: false,
            ) ??
            false;
      }

      if (savedProfile != null) {
        _populateProfileFields(savedProfile);
      }

      // Ensure AI settings are loaded from SQLite (including decrypted key)
      if (aiService != null && AppDatabase.instance.isInitialized) {
        await aiService!.loadSettingsFromDatabase(forceInTest: true);
      }
      _populateAiFieldsFromService();

      // Determine the incomplete step to resume from
      final profileComplete =
          savedProfile != null && ProfileValidator.isProfileComplete(savedProfile);

      if (!profileComplete) {
        currentStep.value = stepProfile;
      } else if (!savedAiVerified) {
        currentStep.value = stepAiProvider;
      } else {
        isAiConnectionVerified.value = true;
        currentStep.value =
            savedStep >= stepVoiceRecognition ? stepVoiceRecognition : stepAiProvider;
      }

      // If resuming directly onto AI step with Ollama selected, check Ollama status
      if (!_isTestEnv &&
          currentStep.value == stepAiProvider &&
          activeAiProvider.value == AiProvider.ollama) {
        fetchOllamaModels();
      }
    } catch (e) {
      debugPrint('[OnboardingController] Note loading initial state: $e');
    } finally {
      isInitializing.value = false;
    }
  }

  Future<void> _saveSetting(String key, String value) async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.appSettingsDao.setSetting(key, value);
    } catch (e) {
      debugPrint('[OnboardingController] Note saving setting $key: $e');
    }
  }

  /// Helper to check whether onboarding has been completed locally.
  static Future<bool> isOnboardingCompleted() async {
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      return await AppDatabase.instance.appSettingsDao.getBool(
            OnboardingStorageKeys.completed,
            defaultValue: false,
          ) ??
          false;
    } catch (e) {
      debugPrint('[OnboardingController] Note checking completion flag: $e');
      return false;
    }
  }

  // --- Navigation Actions ---

  void goBack() {
    if (currentStep.value <= stepProfile) return;
    final prev = currentStep.value - 1;
    currentStep.value = prev;
    _saveSetting(OnboardingStorageKeys.currentStep, prev.toString());
  }

  Future<void> handleNextOrFinish() async {
    switch (currentStep.value) {
      case stepProfile:
        await _submitProfileStep();
        break;
      case stepAiProvider:
        await _submitAiStep();
        break;
      case stepVoiceRecognition:
        await completeOnboarding();
        break;
    }
  }

  // --- Step 1: Student Profile ---

  Future<void> _submitProfileStep() async {
    if (profileAutovalidateMode.value != AutovalidateMode.onUserInteraction) {
      profileAutovalidateMode.value = AutovalidateMode.onUserInteraction;
    }
    final isValid = profileFormKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final updated = ProfileModel(
      firstName: firstNameCtrl.text.trim(),
      lastName: lastNameCtrl.text.trim(),
      semester: semesterCtrl.text.trim(),
      programme: programmeCtrl.text.trim(),
      batch: batchCtrl.text.trim(),
      enrollmentNo: enrollmentCtrl.text.trim(),
      rollNo: rollCtrl.text.trim(),
      email: emailCtrl.text.trim(),
    );

    if (!ProfileValidator.isProfileComplete(updated)) return;

    isSavingProfile.value = true;
    try {
      if (!_isTestEnv || AppDatabase.instance.isInitialized) {
        if (!AppDatabase.instance.isInitialized) {
          await AppDatabase.instance.init();
        }
        await AppDatabase.instance.userProfileDao.insertOrUpdateProfile(updated);
      }

      if (Get.isRegistered<ProfileController>()) {
        final profileCtrl = ProfileController.to;
        profileCtrl.profile.value = updated;
        profileCtrl.requiresInitialSetup.value = false;
        profileCtrl.isProfileCheckComplete.value = true;
      }

      currentStep.value = stepAiProvider;
      await _saveSetting(
        OnboardingStorageKeys.currentStep,
        stepAiProvider.toString(),
      );

      if (!_isTestEnv && activeAiProvider.value == AiProvider.ollama) {
        fetchOllamaModels();
      }
    } catch (e) {
      debugPrint('[OnboardingController] Error saving profile: $e');
      AppSnackbar.show('Could not save profile to local database. Please retry.');
    } finally {
      isSavingProfile.value = false;
    }
  }

  // --- Step 2: AI Provider ---

  void _invalidateAiVerification() {
    if (isAiConnectionVerified.value) {
      isAiConnectionVerified.value = false;
      _saveSetting(OnboardingStorageKeys.aiVerified, 'false');
    }
    aiStatusMessage.value = null;
    aiStatusIsSuccess.value = null;
  }

  void setAiProvider(AiProvider provider) {
    if (activeAiProvider.value == provider) return;
    activeAiProvider.value = provider;
    aiService?.setActiveProvider(provider);
    _invalidateAiVerification();

    if (!_isTestEnv && provider == AiProvider.ollama) {
      fetchOllamaModels();
    }
  }

  void toggleOpenRouterKeyVisibility() {
    isOpenRouterKeyVisible.value = !isOpenRouterKeyVisible.value;
  }

  void onOllamaBaseUrlChanged(String value) {
    _invalidateAiVerification();
    aiService?.setOllamaBaseUrl(value);
  }

  void onOllamaModelChanged(String value) {
    _invalidateAiVerification();
    aiService?.setOllamaModel(value);
  }

  void selectOllamaModel(String model) {
    ollamaModelCtrl.text = model;
    _invalidateAiVerification();
    aiService?.setOllamaModel(model);
  }

  void onOpenRouterApiKeyChanged(String value) {
    _invalidateAiVerification();
    aiService?.setOpenRouterApiKey(value);
  }

  void onOpenRouterModelChanged(String value) {
    _invalidateAiVerification();
    aiService?.setOpenRouterModel(value);
  }

  Future<void> fetchOllamaModels() async {
    final ai = aiService;
    if (ai == null || isFetchingOllamaModels.value) return;

    isFetchingOllamaModels.value = true;
    ollamaModelsError.value = null;
    ai.setOllamaBaseUrl(ollamaBaseUrlCtrl.text);

    try {
      final models = await ai.fetchAvailableModels(provider: AiProvider.ollama);
      hasCheckedOllama.value = true;
      isOllamaRunning.value = true;
      availableOllamaModels.assignAll(models);

      // Auto-select first installed model if none selected yet
      if (models.isNotEmpty && ollamaModelCtrl.text.trim().isEmpty) {
        ollamaModelCtrl.text = models.first;
        ai.setOllamaModel(models.first);
      } else if (ai.ollamaModel.value.isNotEmpty &&
          ollamaModelCtrl.text.trim() != ai.ollamaModel.value) {
        ollamaModelCtrl.text = ai.ollamaModel.value;
      }
    } catch (e) {
      hasCheckedOllama.value = true;
      isOllamaRunning.value = false;
      availableOllamaModels.clear();
      ollamaModelsError.value = e is AiException
          ? e.message
          : 'Ollama is not running at ${ai.ollamaBaseUrl.value}. Start Ollama and click Refresh.';
    } finally {
      isFetchingOllamaModels.value = false;
    }
  }

  Future<void> testAiConnection() async {
    final ai = aiService;
    if (ai == null || isTestingConnection.value) return;

    isTestingConnection.value = true;
    aiStatusMessage.value = null;
    aiStatusIsSuccess.value = null;

    try {
      if (activeAiProvider.value == AiProvider.ollama) {
        ai.setOllamaBaseUrl(ollamaBaseUrlCtrl.text);
        ai.setOllamaModel(ollamaModelCtrl.text);
      } else {
        final key = openRouterApiKeyCtrl.text.trim();
        final model = openRouterModelCtrl.text.trim();
        if (key.isEmpty) {
          isAiConnectionVerified.value = false;
          aiStatusIsSuccess.value = false;
          aiStatusMessage.value = 'Please enter your OpenRouter API key.';
          await _saveSetting(OnboardingStorageKeys.aiVerified, 'false');
          return;
        }
        if (model.isEmpty) {
          isAiConnectionVerified.value = false;
          aiStatusIsSuccess.value = false;
          aiStatusMessage.value = 'Please enter an OpenRouter model name.';
          await _saveSetting(OnboardingStorageKeys.aiVerified, 'false');
          return;
        }
        ai.setOpenRouterApiKey(key);
        ai.setOpenRouterModel(model);
      }

      ai.setActiveProvider(activeAiProvider.value);

      final result = await ai.testConnection(
        provider: activeAiProvider.value,
        baseUrl: activeAiProvider.value == AiProvider.ollama
            ? ollamaBaseUrlCtrl.text.trim()
            : null,
        apiKey: activeAiProvider.value == AiProvider.openRouter
            ? openRouterApiKeyCtrl.text.trim()
            : null,
        model: activeAiProvider.value == AiProvider.ollama
            ? ollamaModelCtrl.text.trim()
            : openRouterModelCtrl.text.trim(),
      );

      if (activeAiProvider.value == AiProvider.ollama) {
        hasCheckedOllama.value = true;
        isOllamaRunning.value = result.isServerReachable;
        availableOllamaModels.assignAll(result.availableModels);
        if (result.isServerReachable) {
          ollamaModelsError.value = null;
        } else {
          ollamaModelsError.value = result.message;
        }
        if (ai.ollamaModel.value.isNotEmpty &&
            ollamaModelCtrl.text.trim() != ai.ollamaModel.value) {
          ollamaModelCtrl.text = ai.ollamaModel.value;
        }
      }

      isAiConnectionVerified.value = result.isSuccess;
      aiStatusIsSuccess.value = result.isSuccess;
      aiStatusMessage.value = result.message;

      await _saveSetting(
        OnboardingStorageKeys.aiVerified,
        result.isSuccess.toString(),
      );
    } finally {
      isTestingConnection.value = false;
    }
  }

  Future<void> _submitAiStep() async {
    if (!isAiConnectionVerified.value) {
      aiStatusIsSuccess.value = false;
      aiStatusMessage.value =
          'Please test and verify your AI connection before continuing.';
      return;
    }
    currentStep.value = stepVoiceRecognition;
    await _saveSetting(
      OnboardingStorageKeys.currentStep,
      stepVoiceRecognition.toString(),
    );
  }

  // --- Step 3: Voice Recognition ---

  Future<void> selectWhisperModel(WhisperSttModel model) async {
    final stt = sttService;
    if (stt == null) {
      selectedWhisperModel.value = model;
      return;
    }
    if (stt.isDownloadingModel.value || stt.isLoadingModel.value) return;
    selectedWhisperModel.value = model;
    await stt.selectModel(model);
    selectedWhisperModel.value = stt.selectedModel.value;
  }

  Future<void> downloadSelectedWhisperModel() async {
    final stt = sttService;
    if (stt == null || stt.isDownloadingModel.value) return;
    final model = selectedWhisperModel.value;
    final ok = await stt.downloadModel(model);
    if (ok) {
      AppSnackbar.show('${model.label} downloaded and ready.');
    }
  }

  void cancelWhisperDownload() {
    sttService?.cancelDownload();
  }

  Future<void> completeOnboarding() async {
    if (!canFinish) return;
    isFinishing.value = true;
    try {
      await _saveSetting(OnboardingStorageKeys.completed, 'true');
      await _saveSetting(
        OnboardingStorageKeys.currentStep,
        stepVoiceRecognition.toString(),
      );

      if (Get.isRegistered<ProfileController>()) {
        ProfileController.to.requiresInitialSetup.value = false;
        ProfileController.to.isProfileCheckComplete.value = true;
      }

      Get.offAllNamed(AppRoutes.home);
    } catch (e) {
      debugPrint('[OnboardingController] Error finishing onboarding: $e');
      AppSnackbar.show('Could not complete setup. Please try again.');
    } finally {
      isFinishing.value = false;
    }
  }

  @override
  void onClose() {
    _sttWorker?.dispose();
    firstNameCtrl.dispose();
    lastNameCtrl.dispose();
    semesterCtrl.dispose();
    programmeCtrl.dispose();
    batchCtrl.dispose();
    enrollmentCtrl.dispose();
    rollCtrl.dispose();
    emailCtrl.dispose();
    ollamaBaseUrlCtrl.dispose();
    ollamaModelCtrl.dispose();
    openRouterApiKeyCtrl.dispose();
    openRouterModelCtrl.dispose();
    super.onClose();
  }
}
