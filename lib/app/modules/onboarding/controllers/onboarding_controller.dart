import 'dart:async';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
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
    discoveredModels.clear();
    selectedModel.value = null;
    openRouterSearchController.clear();
  }

  void toggleOpenRouterKeyVisibility() {
    isOpenRouterKeyVisible.value = !isOpenRouterKeyVisible.value;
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

        final models = await (_aiService != null
            ? _aiService!.fetchOllamaTags(url)
            : _fallbackFetchOllama(url));

        if (models.isEmpty) {
          aiTestSuccess.value = false;
          aiErrorMessage.value =
              'Connected to Ollama, but no local models were found. Install one with `ollama pull llama3.2` and click Retry.';
        } else {
          discoveredModels.assignAll(models);
          // Pre-select llama3.2 if available, or first model
          if (models.contains('llama3.2') ||
              models.any((m) => m.startsWith('llama3.2'))) {
            selectedModel.value = models.firstWhere(
                (m) => m == 'llama3.2' || m.startsWith('llama3.2'),
                orElse: () => models.first);
          } else {
            selectedModel.value = models.first;
          }
          aiTestSuccess.value = true;
          aiStatusMessage.value =
              'Connected to Ollama successfully! Found ${models.length} installed model(s).';
        }
      } else {
        // OpenRouter: Key is required
        final apiKey = openRouterApiKeyController.text.trim();
        if (apiKey.isEmpty) {
          aiTestSuccess.value = false;
          aiErrorMessage.value =
              'OpenRouter API Key is required. Please paste your API key to test connection.';
          isTestingAi.value = false;
          return;
        }

        // Validate Key via GET /auth/key
        if (_aiService != null) {
          await _aiService!.validateOpenRouterKey(apiKey);
        }

        // Fetch Models via GET /models
        final models = await (_aiService != null
            ? _aiService!.fetchOpenRouterModelsList(apiKey)
            : _fallbackFetchOpenRouter(apiKey));

        if (models.isEmpty) {
          aiTestSuccess.value = false;
          aiErrorMessage.value =
              'Connected to OpenRouter, but no models are accessible for this account.';
        } else {
          discoveredModels.assignAll(models);
          const defaultOrModel = 'meta-llama/llama-3.3-70b-instruct';
          if (models.contains(defaultOrModel)) {
            selectedModel.value = defaultOrModel;
          } else {
            selectedModel.value = models.first;
          }
          aiTestSuccess.value = true;
          aiStatusMessage.value =
              'OpenRouter API key validated! Loaded ${models.length} available models.';
        }
      }
    } on DioException catch (e) {
      aiTestSuccess.value = false;
      aiErrorMessage.value = _formatDioError(e, provider);
    } on AiException catch (e) {
      aiTestSuccess.value = false;
      aiErrorMessage.value = e.message;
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
    final res = await dio.get(
      'https://openrouter.ai/api/v1/models',
      options: Options(headers: {'Authorization': 'Bearer $key'}),
    );
    if (res.statusCode == 200 && res.data is Map) {
      final raw = res.data['data'];
      if (raw is List) {
        return raw
            .map((item) => (item is Map && item['id'] != null)
                ? item['id'].toString()
                : '')
            .where((m) => m.isNotEmpty)
            .toList();
      }
    }
    return [];
  }

  List<String> get filteredModels {
    final q = modelSearchQuery.value.toLowerCase().trim();
    if (q.isEmpty) return discoveredModels;
    return discoveredModels
        .where((model) => model.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _persistAiSettings() async {
    isAiSkipped.value = false;
    final provider = selectedAiProvider.value;

    final AiService ai = _aiService ??
        (Get.isRegistered<AiService>() ? AiService.to : Get.put(AiService(), permanent: true));

    ai.setActiveProvider(provider);

    final resolvedModel = (selectedModel.value != null && selectedModel.value!.isNotEmpty)
        ? selectedModel.value!
        : (provider == AiProvider.ollama ? ai.ollamaModel.value : ai.openRouterModel.value);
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
    openRouterSearchController.dispose();
    super.onClose();
  }
}
