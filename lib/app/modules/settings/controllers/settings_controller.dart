import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../services/tts_service.dart';

class SettingsController extends GetxController {
  final String screenTitle = 'Settings';

  // --- Theme & Appearance ---
  final Rx<ThemeMode> themeMode = ThemeMode.system.obs;

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    Get.changeThemeMode(mode);
  }

  // --- AI Coach Voice (TtsService Integrated) ---
  final Rx<CoachVoiceGender> selectedVoice = CoachVoiceGender.male.obs;
  final RxDouble voiceVolume = 0.80.obs; // 0.0 to 1.0 (80%)
  final RxDouble speechSpeed = 1.0.obs; // 0.5 to 2.0 (1.0x)
  final RxBool isMuted = false.obs;
  final RxBool isPlayingTestVoice = false.obs;

  Worker? _ttsWorker;

  static const String samplePhrase =
      "Hello! I'm your DuTalk AI speech coach. Let's practice your pronunciation and pacing together.";

  @override
  void onInit() {
    super.onInit();
    _initTtsSync();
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
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setVoiceGender(gender);
    }
    if (isPlayingTestVoice.value) {
      startTestVoice();
    }
  }

  void setVolume(double value) {
    voiceVolume.value = value.clamp(0.0, 1.0);
    if (isMuted.value && value > 0) {
      isMuted.value = false;
    }
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.setVolume(value);
    }
  }

  void toggleMute() {
    isMuted.value = !isMuted.value;
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.toggleMute();
    }
  }

  void setSpeechSpeed(double value) {
    final clamped = double.parse(value.clamp(0.5, 2.0).toStringAsFixed(2));
    speechSpeed.value = clamped;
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
  }

  @override
  void onClose() {
    _ttsWorker?.dispose();
    stopTestVoice();
    super.onClose();
  }
}
