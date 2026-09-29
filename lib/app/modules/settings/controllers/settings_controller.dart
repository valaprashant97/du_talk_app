import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/enums/practice_enums.dart';

class SettingsController extends GetxController {
  final String screenTitle = 'Settings';

  // --- Theme & Appearance ---
  final Rx<ThemeMode> themeMode = ThemeMode.system.obs;

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    Get.changeThemeMode(mode);
  }

  // --- AI Coach Voice (Pure UI Preference State) ---
  final Rx<CoachVoiceGender> selectedVoice = CoachVoiceGender.male.obs;
  final RxDouble voiceVolume = 0.80.obs; // 0.0 to 1.0 (80%)
  final RxDouble speechSpeed = 1.0.obs; // 0.5 to 2.0 (1.0x)
  final RxBool isMuted = false.obs;
  final RxBool isPlayingTestVoice = false.obs;

  Timer? _testVoiceTimer;

  static const String samplePhrase =
      "Hello! I'm your DuTalk AI speech coach. Let's practice your pronunciation and pacing together.";

  void setVoiceGender(CoachVoiceGender gender) {
    selectedVoice.value = gender;
    if (isPlayingTestVoice.value) {
      startTestVoice();
    }
  }

  void setVolume(double value) {
    voiceVolume.value = value.clamp(0.0, 1.0);
    if (isMuted.value && value > 0) {
      isMuted.value = false;
    }
  }

  void toggleMute() {
    isMuted.value = !isMuted.value;
  }

  void setSpeechSpeed(double value) {
    speechSpeed.value = double.parse(value.clamp(0.5, 2.0).toStringAsFixed(2));
  }

  void toggleTestVoice() {
    if (isPlayingTestVoice.value) {
      stopTestVoice();
    } else {
      startTestVoice();
    }
  }

  void startTestVoice() {
    _testVoiceTimer?.cancel();
    isPlayingTestVoice.value = true;
    final durationMs = (3500 / speechSpeed.value).clamp(1500, 6000).toInt();
    _testVoiceTimer = Timer(Duration(milliseconds: durationMs), () {
      isPlayingTestVoice.value = false;
    });
  }

  void stopTestVoice() {
    _testVoiceTimer?.cancel();
    _testVoiceTimer = null;
    isPlayingTestVoice.value = false;
  }

  void resetVoiceSettings() {
    selectedVoice.value = CoachVoiceGender.male;
    voiceVolume.value = 0.80;
    speechSpeed.value = 1.0;
    isMuted.value = false;
    stopTestVoice();
  }

  void resetDefaults() {
    setThemeMode(ThemeMode.system);
    resetVoiceSettings();
  }

  @override
  void onClose() {
    _testVoiceTimer?.cancel();
    super.onClose();
  }
}
