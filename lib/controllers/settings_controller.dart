import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';

enum CoachVoiceGender {
  male,
  female,
}

class SettingsController extends GetxController {
  final String screenTitle = 'Settings';

  // --- Theme & Appearance ---
  final Rx<ThemeMode> themeMode = ThemeMode.system.obs;

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    Get.changeThemeMode(mode);
  }

  // --- AI Coach Voice ---
  final Rx<CoachVoiceGender> selectedVoice = CoachVoiceGender.male.obs;
  final RxDouble voiceVolume = 0.80.obs; // 0.0 to 1.0 (80%)
  final RxDouble speechSpeed = 1.0.obs; // 0.5 to 2.0 (1.0x)
  final RxBool isMuted = false.obs;
  final RxBool isPlayingTestVoice = false.obs;

  late final FlutterTts _flutterTts;
  List<dynamic> _availableVoices = [];
  Timer? _testVoiceTimer;

  static const String samplePhrase =
      "Hello! I'm your DuTalk AI speech coach. Let's practice your pronunciation and pacing together.";

  @override
  void onInit() {
    super.onInit();
    _initTts();
  }

  void _initTts() {
    try {
      _flutterTts = FlutterTts();

      _flutterTts.setStartHandler(() {
        isPlayingTestVoice.value = true;
      });

      _flutterTts.setCompletionHandler(() {
        _testVoiceTimer?.cancel();
        _testVoiceTimer = null;
        isPlayingTestVoice.value = false;
      });

      _flutterTts.setCancelHandler(() {
        _testVoiceTimer?.cancel();
        _testVoiceTimer = null;
        isPlayingTestVoice.value = false;
      });

      _flutterTts.setErrorHandler((msg) {
        debugPrint('TTS Error: $msg');
        _testVoiceTimer?.cancel();
        _testVoiceTimer = null;
        isPlayingTestVoice.value = false;
      });

      _loadAvailableVoices();
    } catch (e) {
      debugPrint('TTS Init Exception: $e');
    }
  }

  Future<T?> _safeTtsCall<T>(Future<T> Function() call) async {
    try {
      return await call().timeout(const Duration(milliseconds: 250));
    } catch (e) {
      return null;
    }
  }

  Future<void> _loadAvailableVoices() async {
    final voices = await _safeTtsCall(() => _flutterTts.getVoices);
    if (voices is List) {
      _availableVoices = voices;
    }
  }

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
    if (isPlayingTestVoice.value) {
      _safeTtsCall(() => _flutterTts.setVolume(isMuted.value ? 0.0 : voiceVolume.value));
    }
  }

  void toggleMute() {
    isMuted.value = !isMuted.value;
    if (isPlayingTestVoice.value) {
      _safeTtsCall(() => _flutterTts.setVolume(isMuted.value ? 0.0 : voiceVolume.value));
    }
  }

  void setSpeechSpeed(double value) {
    speechSpeed.value = double.parse(value.clamp(0.5, 2.0).toStringAsFixed(2));
    if (isPlayingTestVoice.value) {
      _safeTtsCall(() => _flutterTts.setSpeechRate(speechSpeed.value));
    }
  }

  void toggleTestVoice() {
    if (isPlayingTestVoice.value) {
      stopTestVoice();
    } else {
      startTestVoice();
    }
  }

  Future<void> _configureTtsForCurrentSettings() async {
    await _safeTtsCall(() => _flutterTts.setLanguage("en-US"));

    final double targetVol = isMuted.value ? 0.0 : voiceVolume.value;
    await _safeTtsCall(() => _flutterTts.setVolume(targetVol));
    await _safeTtsCall(() => _flutterTts.setSpeechRate(speechSpeed.value));

    final isMale = selectedVoice.value == CoachVoiceGender.male;

    // Adjust pitch: male pitch lower (0.85), female pitch higher (1.25)
    await _safeTtsCall(() => _flutterTts.setPitch(isMale ? 0.85 : 1.25));

    // Attempt matching system voices if available
    if (_availableVoices.isNotEmpty) {
      Map<String, String>? matchingVoice;
      final targetKeywords = isMale
          ? ['james', 'david', 'male', 'guy', 'george', 'mark', 'richard']
          : ['sophia', 'zira', 'female', 'aria', 'jenny', 'samantha', 'victoria'];

      for (final voice in _availableVoices) {
        if (voice is Map) {
          final name = (voice['name'] ?? '').toString().toLowerCase();
          final locale = (voice['locale'] ?? '').toString().toLowerCase();

          if (locale.contains('en')) {
            for (final kw in targetKeywords) {
              if (name.contains(kw)) {
                matchingVoice = {
                  'name': voice['name'].toString(),
                  'locale': voice['locale'].toString(),
                };
                break;
              }
            }
          }
          if (matchingVoice != null) break;
        }
      }

      if (matchingVoice != null) {
        await _safeTtsCall(() => _flutterTts.setVoice(matchingVoice!));
      }
    }
  }

  Future<void> startTestVoice() async {
    _testVoiceTimer?.cancel();
    _testVoiceTimer = null;
    isPlayingTestVoice.value = true;

    await _safeTtsCall(() => _flutterTts.stop());
    await _configureTtsForCurrentSettings();

    await _safeTtsCall(() => _flutterTts.speak(samplePhrase));

    _scheduleFallbackTimer();
  }

  void _scheduleFallbackTimer() {
    _testVoiceTimer?.cancel();
    final durationMs = (3500 / speechSpeed.value).clamp(1500, 6000).toInt();
    _testVoiceTimer = Timer(Duration(milliseconds: durationMs), () {
      if (isPlayingTestVoice.value) {
        isPlayingTestVoice.value = false;
      }
    });
  }

  Future<void> stopTestVoice() async {
    _testVoiceTimer?.cancel();
    _testVoiceTimer = null;
    await _safeTtsCall(() => _flutterTts.stop());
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

  void resetSettings() => resetDefaults();

  @override
  void onClose() {
    _testVoiceTimer?.cancel();
    _testVoiceTimer = null;
    _safeTtsCall(() => _flutterTts.stop());
    super.onClose();
  }
}


