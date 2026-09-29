import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import '../enums/practice_enums.dart';

class TtsService extends GetxService {
  static TtsService get to => Get.find<TtsService>();

  late FlutterTts _flutterTts;

  final RxBool isSpeaking = false.obs;
  final RxnString currentSpeakingId = RxnString();
  final RxBool isInitialized = false.obs;
  final RxList<Map<String, String>> availableVoices = <Map<String, String>>[].obs;

  @override
  void onInit() {
    super.onInit();
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      _flutterTts = FlutterTts();

      _flutterTts.setStartHandler(() {
        isSpeaking.value = true;
      });

      _flutterTts.setCompletionHandler(() {
        isSpeaking.value = false;
        currentSpeakingId.value = null;
      });

      _flutterTts.setCancelHandler(() {
        isSpeaking.value = false;
        currentSpeakingId.value = null;
      });

      _flutterTts.setErrorHandler((msg) {
        debugPrint('TTS Error: $msg');
        isSpeaking.value = false;
        currentSpeakingId.value = null;
      });

      // Fetch available voices on platforms that support it
      try {
        final rawVoices = await _flutterTts.getVoices;
        if (rawVoices != null && rawVoices is List) {
          final voiceList = <Map<String, String>>[];
          for (final v in rawVoices) {
            if (v is Map) {
              final name = v['name']?.toString() ?? '';
              final locale = (v['locale'] ?? v['lang'])?.toString() ?? '';
              if (name.isNotEmpty) {
                voiceList.add({'name': name, 'locale': locale});
              }
            }
          }
          availableVoices.assignAll(voiceList);
        }
      } catch (e) {
        debugPrint('Could not fetch voices list: $e');
      }

      await _flutterTts.setLanguage("en-US");
      isInitialized.value = true;
    } catch (e) {
      debugPrint('TTS Initialization failed: $e');
    }
  }

  Future<void> setVoiceGender(CoachVoiceGender gender) async {
    if (!isInitialized.value) return;

    try {
      final isMale = gender == CoachVoiceGender.male;
      Map<String, String>? selectedVoiceMap;

      if (availableVoices.isNotEmpty) {
        final maleKeywords = ['male', 'david', 'george', 'guy', 'mark', 'stefan', 'richard', 'james'];
        final femaleKeywords = ['female', 'zira', 'hazel', 'jenny', 'susan', 'eva', 'samantha', 'victoria', 'sophia'];
        final targetKeywords = isMale ? maleKeywords : femaleKeywords;

        // Try to find matching voice in English voices first
        final englishVoices = availableVoices.where((v) {
          final locale = (v['locale'] ?? '').toLowerCase();
          return locale.contains('en');
        }).toList();

        final searchPool = englishVoices.isNotEmpty ? englishVoices : availableVoices;

        for (final voice in searchPool) {
          final name = (voice['name'] ?? '').toLowerCase();
          if (targetKeywords.any((kw) => name.contains(kw))) {
            selectedVoiceMap = voice;
            break;
          }
        }
      }

      if (selectedVoiceMap != null) {
        await _flutterTts.setVoice(selectedVoiceMap);
      } else {
        // Fallback: set standard English locale
        await _flutterTts.setLanguage("en-US");
      }
    } catch (e) {
      debugPrint('Error setting voice gender: $e');
    }
  }

  Future<void> setVolume(double volume) async {
    if (!isInitialized.value) return;
    try {
      final safeVolume = volume.clamp(0.0, 1.0);
      await _flutterTts.setVolume(safeVolume);
    } catch (e) {
      debugPrint('Error setting volume: $e');
    }
  }

  Future<void> setSpeechRate(double rate) async {
    if (!isInitialized.value) return;
    try {
      // flutter_tts speech rate: 1.0 standard rate maps differently per OS
      // On iOS/MacOS: 0.5 is default rate. On Android/Windows: ~0.5 to 1.0 is standard.
      double osRate = rate * 0.5;
      if (kIsWeb) {
        osRate = rate;
      } else if (Platform.isAndroid || Platform.isWindows) {
        osRate = rate * 0.5;
      } else if (Platform.isIOS || Platform.isMacOS) {
        osRate = rate * 0.5;
      }
      await _flutterTts.setSpeechRate(osRate.clamp(0.1, 1.0));
    } catch (e) {
      debugPrint('Error setting speech rate: $e');
    }
  }

  Future<void> speak(String text, {String? id}) async {
    if (text.trim().isEmpty) return;

    try {
      if (isSpeaking.value) {
        await stop();
      }

      currentSpeakingId.value = id;
      isSpeaking.value = true;
      final result = await _flutterTts.speak(text);
      if (result == 0) {
        // 0 indicates failure on some native platforms
        isSpeaking.value = false;
        currentSpeakingId.value = null;
      }
    } catch (e) {
      debugPrint('Error speaking text: $e');
      isSpeaking.value = false;
      currentSpeakingId.value = null;
    }
  }

  Future<void> stop() async {
    isSpeaking.value = false;
    currentSpeakingId.value = null;
    try {
      await _flutterTts.stop();
    } catch (e) {
      debugPrint('Error stopping TTS: $e');
    }
  }

  @override
  void onClose() {
    stop();
    super.onClose();
  }
}
