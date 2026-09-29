import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/services/tts_service.dart';

class SettingsController extends GetxController {
  final String screenTitle = 'Settings';
  late final GetStorage _box;

  // --- Theme & Appearance ---
  final Rx<ThemeMode> themeMode = ThemeMode.system.obs;

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    Get.changeThemeMode(mode);
    _writeStorage('theme_mode', mode.name);
  }

  // --- AI Coach Voice Settings ---
  final Rx<CoachVoiceGender> selectedVoice = CoachVoiceGender.male.obs;
  final RxDouble voiceVolume = 0.80.obs; // 0.0 to 1.0 (80%)
  final RxDouble speechSpeed = 1.0.obs; // 0.5 to 2.0 (1.0x)
  final RxBool isMuted = false.obs;

  final RxBool _testVoiceActive = false.obs;

  bool get isPlayingTestVoice {
    if (Get.isRegistered<TtsService>()) {
      final tts = TtsService.to;
      return tts.isSpeaking.value && tts.currentSpeakingId.value == 'test_voice';
    }
    return _testVoiceActive.value;
  }

  static const String samplePhrase =
      "Hello! I'm your DuTalk AI speech coach. Let's practice your pronunciation and pacing together.";

  @override
  void onInit() {
    super.onInit();
    try {
      _box = GetStorage();
      _loadSettings();
    } catch (e) {
      debugPrint('GetStorage not initialized in current scope: $e');
    }
  }

  void _writeStorage(String key, dynamic value) {
    try {
      _box.write(key, value);
    } catch (_) {}
  }

  void _loadSettings() {
    // Theme Mode
    final storedTheme = _box.read<String>('theme_mode');
    if (storedTheme != null) {
      themeMode.value = ThemeMode.values.firstWhere(
        (e) => e.name == storedTheme,
        orElse: () => ThemeMode.system,
      );
    }

    // Voice Gender
    final storedGender = _box.read<String>('voice_gender');
    if (storedGender != null) {
      selectedVoice.value = storedGender == 'female'
          ? CoachVoiceGender.female
          : CoachVoiceGender.male;
    }

    // Volume
    final storedVolume = _box.read<double>('voice_volume');
    if (storedVolume != null) {
      voiceVolume.value = storedVolume.clamp(0.0, 1.0);
    }

    // Muted
    final storedMute = _box.read<bool>('is_muted');
    if (storedMute != null) {
      isMuted.value = storedMute;
    }

    // Speech Speed
    final storedSpeed = _box.read<double>('speech_speed');
    if (storedSpeed != null) {
      speechSpeed.value = storedSpeed.clamp(0.5, 2.0);
    }

    _applyToTts();
  }

  void _applyToTts() {
    if (Get.isRegistered<TtsService>()) {
      final tts = TtsService.to;
      final effectiveVolume = isMuted.value ? 0.0 : voiceVolume.value;
      tts.setVolume(effectiveVolume);
      tts.setSpeechRate(speechSpeed.value);
      tts.setVoiceGender(selectedVoice.value);
    }
  }

  void setVoiceGender(CoachVoiceGender gender) {
    selectedVoice.value = gender;
    _writeStorage('voice_gender', gender.name);
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setVoiceGender(gender);
    }
    if (isPlayingTestVoice) {
      startTestVoice();
    }
  }

  void setVolume(double value) {
    voiceVolume.value = value.clamp(0.0, 1.0);
    _writeStorage('voice_volume', voiceVolume.value);
    if (isMuted.value && value > 0) {
      isMuted.value = false;
      _writeStorage('is_muted', false);
    }
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setVolume(isMuted.value ? 0.0 : voiceVolume.value);
    }
  }

  void toggleMute() {
    isMuted.value = !isMuted.value;
    _writeStorage('is_muted', isMuted.value);
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setVolume(isMuted.value ? 0.0 : voiceVolume.value);
    }
  }

  void setSpeechSpeed(double value) {
    speechSpeed.value = double.parse(value.clamp(0.5, 2.0).toStringAsFixed(2));
    _writeStorage('speech_speed', speechSpeed.value);
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setSpeechRate(speechSpeed.value);
    }
    if (isPlayingTestVoice) {
      startTestVoice();
    }
  }

  void toggleTestVoice() {
    if (isPlayingTestVoice) {
      stopTestVoice();
    } else {
      startTestVoice();
    }
  }

  void startTestVoice() {
    _testVoiceActive.value = true;
    if (Get.isRegistered<TtsService>()) {
      _applyToTts();
      TtsService.to.speak(samplePhrase, id: 'test_voice');
    }
  }

  void stopTestVoice() {
    _testVoiceActive.value = false;
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
  }

  void resetVoiceSettings() {
    selectedVoice.value = CoachVoiceGender.male;
    voiceVolume.value = 0.80;
    speechSpeed.value = 1.0;
    isMuted.value = false;
    _writeStorage('voice_gender', 'male');
    _writeStorage('voice_volume', 0.80);
    _writeStorage('speech_speed', 1.0);
    _writeStorage('is_muted', false);
    _applyToTts();
    stopTestVoice();
  }

  void resetDefaults() {
    setThemeMode(ThemeMode.system);
    resetVoiceSettings();
  }

  @override
  void onClose() {
    stopTestVoice();
    super.onClose();
  }
}
