import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../data/database/app_database.dart';
import '../../../data/enums/ai_provider.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../services/ai_service.dart';
import '../../../services/tts_service.dart';
import '../../../services/whisper_stt_service.dart';

class SettingsController extends GetxController {
  static SettingsController get to => Get.find<SettingsController>();
  final String screenTitle = 'Settings';

  // --- Theme & Appearance ---
  final Rx<ThemeMode> themeMode = ThemeMode.system.obs;

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    Get.changeThemeMode(mode);
    _saveSettingToDb('theme_mode', mode.name);
  }

  // --- AI Coach Voice (TtsService Integrated) ---
  final Rx<CoachVoiceGender> selectedVoice = CoachVoiceGender.male.obs;
  final RxDouble voiceVolume = 0.80.obs; // 0.0 to 1.0 (80%)
  final RxDouble speechSpeed = 1.0.obs; // 0.5 to 2.0 (1.0x)
  final RxBool isMuted = false.obs;
  final RxBool isPlayingTestVoice = false.obs;

  Worker? _ttsWorker;
  Worker? _sttWorker;

  // --- Whisper STT Model (WhisperSttService Integrated) ---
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

  static const String samplePhrase =
      "Hello! I'm your DuTalk AI speech coach. Let's practice your pronunciation and pacing together.";

  // --- AI Provider & Model (AiService Integrated) ---
  AiService? get aiService =>
      Get.isRegistered<AiService>() ? AiService.to : null;

  final Rx<AiProvider> activeAiProvider = AiProvider.ollama.obs;
  final RxBool isOpenRouterKeyVisible = false.obs;
  final RxnString ollamaModelsError = RxnString();

  late final TextEditingController ollamaBaseUrlController;
  late final TextEditingController ollamaModelController;
  late final TextEditingController openRouterApiKeyController;
  late final TextEditingController openRouterModelController;

  @override
  void onInit() {
    super.onInit();
    _initTtsSync();
    _initAiSync();
    _initSttSync();
    _loadSettingsFromDb();
  }

  void _initSttSync() {
    if (!Get.isRegistered<WhisperSttService>()) {
      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt, permanent: true);
      stt.initSync();
    }

    final stt = WhisperSttService.to;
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

  Future<void> setWhisperModel(WhisperSttModel model) async {
    final stt = sttService;
    if (stt == null) {
      selectedWhisperModel.value = model;
      return;
    }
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
    } else if (stt.statusMessage.value == 'Download cancelled') {
      AppSnackbar.show('${model.label} download cancelled.');
    } else {
      final err = stt.errorMessage.value?.trim();
      AppSnackbar.show(
        (err != null && err.isNotEmpty)
            ? err
            : 'Failed to download ${model.label}.',
      );
    }
  }

  Future<bool> deleteSelectedWhisperModel() async {
    final stt = sttService;
    if (stt == null) return false;
    final model = selectedWhisperModel.value;
    final deleted = await stt.deleteModel(model);
    if (deleted) {
      AppSnackbar.show('${model.label} deleted.');
    } else {
      final err = stt.errorMessage.value?.trim();
      AppSnackbar.show(
        (err != null && err.isNotEmpty)
            ? err
            : 'Failed to delete ${model.label}.',
      );
    }
    return deleted;
  }

  void cancelWhisperModelDownload() {
    sttService?.cancelDownload();
  }

  void _initTtsSync() {
    if (Get.isRegistered<TtsService>()) {
      final tts = TtsService.to;
      selectedVoice.value = tts.selectedVoiceGender.value;
      voiceVolume.value = tts.voiceVolume.value;
      speechSpeed.value = tts.speechSpeed.value;
      isMuted.value = tts.isMuted.value;

      _ttsWorker = everAll([tts.isPlaying, tts.currentlySpeakingId], (_) {
        isPlayingTestVoice.value =
            tts.isPlaying.value && tts.currentlySpeakingId.value == 'test_voice';
      });
    }
  }

  void _initAiSync() {
    if (!Get.isRegistered<AiService>()) {
      final ai = AiService();
      Get.put<AiService>(ai, permanent: true);
      ai.initSync();
    }

    final ai = AiService.to;
    activeAiProvider.value = ai.activeProvider.value;

    ollamaBaseUrlController =
        TextEditingController(text: ai.ollamaBaseUrl.value);
    ollamaModelController = TextEditingController(text: ai.ollamaModel.value);

    openRouterApiKeyController =
        TextEditingController(text: ai.openRouterApiKey.value);
    openRouterModelController =
        TextEditingController(text: ai.openRouterModel.value);

    final isTestEnv = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (!isTestEnv && activeAiProvider.value == AiProvider.ollama) {
      fetchAiModels();
    }
  }

  

  /// Synchronizes all field controllers with active values in AiService.
  void syncWithAiService() {
    final ai = aiService;
    if (ai == null) return;
    activeAiProvider.value = ai.activeProvider.value;
    ollamaBaseUrlController.text = ai.ollamaBaseUrl.value;
    ollamaModelController.text = ai.ollamaModel.value;
    openRouterApiKeyController.text = ai.openRouterApiKey.value;
    openRouterModelController.text = ai.openRouterModel.value;
  }

  // --- AI Provider Methods ---

  void setAiProvider(AiProvider provider) {
    activeAiProvider.value = provider;
    aiService?.setActiveProvider(provider);
    final isTestEnv = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (!isTestEnv &&
        provider == AiProvider.ollama &&
        (aiService?.availableOllamaModels.isEmpty ?? true)) {
      fetchAiModels();
    }
  }

  void setOllamaModel(String model) {
    ollamaModelController.text = model;
    aiService?.setOllamaModel(model);
  }

  void setOpenRouterModel(String model) {
    openRouterModelController.text = model;
    aiService?.setOpenRouterModel(model);
  }

  void saveAiSettings() {
    final ai = aiService;
    if (ai == null) return;

    if (activeAiProvider.value == AiProvider.ollama) {
      ai.setOllamaBaseUrl(ollamaBaseUrlController.text);
      ai.setOllamaModel(ollamaModelController.text);
    } else {
      ai.setOpenRouterApiKey(openRouterApiKeyController.text);
      ai.setOpenRouterModel(openRouterModelController.text);
    }

    ai.setActiveProvider(activeAiProvider.value);
  }

  Future<void> testAiConnection() async {
    final ai = aiService;
    if (ai == null) return;

    // Apply active fields first
    if (activeAiProvider.value == AiProvider.ollama) {
      ai.setOllamaBaseUrl(ollamaBaseUrlController.text);
      ai.setOllamaModel(ollamaModelController.text);
    } else {
      ai.setOpenRouterApiKey(openRouterApiKeyController.text);
    }

    final result = await ai.testConnection(provider: activeAiProvider.value);
    if (activeAiProvider.value == AiProvider.ollama &&
        ai.ollamaModel.value.isNotEmpty &&
        ollamaModelController.text != ai.ollamaModel.value) {
      ollamaModelController.text = ai.ollamaModel.value;
    }
    AppSnackbar.show(
      result.message,
      duration: const Duration(seconds: 4),
    );
  }

  Future<void> fetchAiModels() async {
    final ai = aiService;
    if (ai == null) return;

    ollamaModelsError.value = null;
    if (activeAiProvider.value == AiProvider.ollama) {
      ai.setOllamaBaseUrl(ollamaBaseUrlController.text);
    }

    try {
      await ai.fetchAvailableModels(provider: activeAiProvider.value);
      if (activeAiProvider.value == AiProvider.ollama &&
          ai.ollamaModel.value.isNotEmpty &&
          ollamaModelController.text.trim() != ai.ollamaModel.value) {
        ollamaModelController.text = ai.ollamaModel.value;
      }
    } catch (e) {
      if (activeAiProvider.value == AiProvider.ollama) {
        ollamaModelsError.value = e is AiException
            ? e.message
            : 'Unable to reach Ollama at ${ai.ollamaBaseUrl.value}. Ensure Ollama is running (`ollama serve`) and click Refresh.';
      }
    }
  }

  void resetAiSettings() {
    aiService?.resetToDefaults();
    if (aiService != null) {
      activeAiProvider.value = aiService!.activeProvider.value;
      ollamaBaseUrlController.text = aiService!.ollamaBaseUrl.value;
      ollamaModelController.text = aiService!.ollamaModel.value;
      openRouterApiKeyController.text = aiService!.openRouterApiKey.value;
      openRouterModelController.text = aiService!.openRouterModel.value;
    }
  }

  void toggleOpenRouterKeyVisibility() {
    isOpenRouterKeyVisible.value = !isOpenRouterKeyVisible.value;
  }

  // --- Voice Persona & TTS Methods ---

  String get maleVoiceTag {
    if (Get.isRegistered<TtsService>()) {
      final name = TtsService.to.bestMaleVoiceName ?? '';
      if (name.isNotEmpty) {
        final clean = name
            .replaceAll('Desktop', '')
            .replaceAll('Microsoft', '')
            .replaceAll('(Online)', '')
            .replaceAll('(Natural)', '')
            .trim();
        final lower = name.toLowerCase();
        final isNatural = lower.contains('natural') ||
            lower.contains('neural') ||
            lower.contains('premium') ||
            lower.contains('enhanced') ||
            lower == 'alex';
        if (isNatural) {
          return '$clean • Natural Human Male';
        }
        return '$clean • Resonant Male';
      }
    }
    return 'Mark / Guy • US Accent';
  }

  String get femaleVoiceTag {
    if (Get.isRegistered<TtsService>()) {
      final name = TtsService.to.bestFemaleVoiceName ?? '';
      if (name.isNotEmpty) {
        final clean = name
            .replaceAll('Desktop', '')
            .replaceAll('Microsoft', '')
            .replaceAll('(Online)', '')
            .replaceAll('(Natural)', '')
            .trim();
        final lower = name.toLowerCase();
        final isNatural = lower.contains('natural') ||
            lower.contains('neural') ||
            lower.contains('premium') ||
            lower.contains('enhanced');
        if (isNatural) {
          return '$clean • Natural Human Female';
        }
        return '$clean • Articulate Female';
      }
    }
    return 'Zira / Jenny • US Accent';
  }

  void setVoiceGender(CoachVoiceGender gender) {
    selectedVoice.value = gender;
    _saveSettingToDb('tts_voice_gender', gender.name);
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setVoiceGender(gender);
    }
    if (isPlayingTestVoice.value) {
      startTestVoice();
    }
  }

  void setVolume(double value) {
    voiceVolume.value = value.clamp(0.0, 1.0);
    _saveSettingToDb('tts_voice_volume', voiceVolume.value.toString());
    if (isMuted.value && value > 0) {
      isMuted.value = false;
    }
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setVolume(value);
    }
  }

  void toggleMute() {
    isMuted.value = !isMuted.value;
    _saveSettingToDb('tts_is_muted', isMuted.value.toString());
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.toggleMute();
    }
  }

  void setSpeechSpeed(double value) {
    final clamped = double.parse(value.clamp(0.5, 2.0).toStringAsFixed(2));
    speechSpeed.value = clamped;
    _saveSettingToDb('tts_speech_speed', clamped.toString());
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setSpeechSpeed(clamped);
    }
  }

  void toggleTestVoice() {
    if (isPlayingTestVoice.value) {
      stopTestVoice();
    } else {
      startTestVoice();
    }
  }

  void startTestVoice() {
    isPlayingTestVoice.value = true;
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.speak(
        samplePhrase,
        utteranceId: 'test_voice',
        gender: selectedVoice.value,
        volume: voiceVolume.value,
        speed: speechSpeed.value,
      );
    }
  }

  void stopTestVoice() {
    isPlayingTestVoice.value = false;
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
  }

  void resetVoiceSettings() {
    selectedVoice.value = CoachVoiceGender.male;
    voiceVolume.value = 0.80;
    speechSpeed.value = 1.0;
    isMuted.value = false;
    stopTestVoice();
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.resetDefaults();
    }
  }

  void resetDefaults() {
    setThemeMode(ThemeMode.system);
    resetVoiceSettings();
    resetAiSettings();
    setWhisperModel(WhisperSttModel.baseEn);
  }

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> _saveSettingToDb(String key, String value) async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.appSettingsDao.setSetting(key, value);
    } catch (e) {
      debugPrint('[SettingsController] Note saving setting to SQLite: $e');
    }
  }

  Future<void> _loadSettingsFromDb() async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final savedTheme =
          await AppDatabase.instance.appSettingsDao.getSetting('theme_mode');
      if (savedTheme != null) {
        if (savedTheme == ThemeMode.dark.name) {
          themeMode.value = ThemeMode.dark;
        } else if (savedTheme == ThemeMode.light.name) {
          themeMode.value = ThemeMode.light;
        } else if (savedTheme == ThemeMode.system.name) {
          themeMode.value = ThemeMode.system;
        }
      }

      // Ensure AI configuration is fully loaded from SQLite into AiService and Settings
      if (aiService != null) {
        await aiService!.loadSettingsFromDatabase(forceInTest: true);
        syncWithAiService();
      }
    } catch (e) {
      debugPrint('[SettingsController] Note loading settings from SQLite: $e');
    }
  }

  @override
  void onClose() {
    _ttsWorker?.dispose();
    _sttWorker?.dispose();
    stopTestVoice();
    ollamaBaseUrlController.dispose();
    ollamaModelController.dispose();
    openRouterApiKeyController.dispose();
    openRouterModelController.dispose();
    super.onClose();
  }
}
