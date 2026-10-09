import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../data/enums/practice_enums.dart';

class TtsService extends GetxService {
  static TtsService get to => Get.find<TtsService>();

  final FlutterTts _flutterTts = FlutterTts();
  GetStorage? _storage;

  // --- Reactive Observables ---
  final RxBool isPlaying = false.obs;
  final RxBool isPaused = false.obs;
  final RxnString currentlySpeakingId = RxnString();

  final Rx<CoachVoiceGender> selectedVoiceGender = CoachVoiceGender.male.obs;
  final RxDouble voiceVolume = 0.80.obs; // 0.0 to 1.0
  final RxDouble speechSpeed = 1.0.obs; // 0.5 to 2.0 (UI scale)
  final RxBool isMuted = false.obs;

  // Discovered voices list
  final RxList<Map<String, String>> availableVoices =
      <Map<String, String>>[].obs;
  final Rxn<Map<String, String>> activeVoice = Rxn<Map<String, String>>();

  Map<String, String>? _bestMaleVoice;
  Map<String, String>? _bestFemaleVoice;

  Timer? _mockFallbackTimer;

  // Storage keys
  static const String _keyVolume = 'tts_voice_volume';
  static const String _keySpeed = 'tts_speech_speed';
  static const String _keyGender = 'tts_selected_gender';
  static const String _keyMuted = 'tts_is_muted';
  static const String _keyMaleVoiceName = 'tts_male_voice_name';
  static const String _keyMaleVoiceLocale = 'tts_male_voice_locale';
  static const String _keyFemaleVoiceName = 'tts_female_voice_name';
  static const String _keyFemaleVoiceLocale = 'tts_female_voice_locale';

  String? get bestMaleVoiceName => _bestMaleVoice?['name'];
  String? get bestFemaleVoiceName => _bestFemaleVoice?['name'];
  Map<String, String>? get bestMaleVoice => _bestMaleVoice;
  Map<String, String>? get bestFemaleVoice => _bestFemaleVoice;

  /// Asynchronous initialization for real app startup
  Future<TtsService> init() async {
    _initStorage();
    _loadSettings();
    _setupTtsHandlers();
    await _discoverAndSelectVoices();
    return this;
  }

  /// Safe synchronous initialization for tests/bindings
  void initSync() {
    _initStorage();
    _loadSettings();
    _setupTtsHandlers();
    _discoverAndSelectVoices();
  }

  final Map<String, dynamic> _inMemoryStorage = {};

  void _initStorage() {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      _storage = null;
      return;
    }
    try {
      _storage = GetStorage();
    } catch (e) {
      debugPrint('[TtsService] GetStorage fallback: $e');
      _storage = null;
    }
  }

  void _loadSettings() {
    try {
      final double? storedVol = _storage != null
          ? _storage!.read<double>(_keyVolume)
          : _inMemoryStorage[_keyVolume] as double?;
      if (storedVol != null) {
        voiceVolume.value = storedVol.clamp(0.0, 1.0);
      }

      final double? storedSpd = _storage != null
          ? _storage!.read<double>(_keySpeed)
          : _inMemoryStorage[_keySpeed] as double?;
      if (storedSpd != null) {
        speechSpeed.value = storedSpd.clamp(0.5, 2.0);
      }

      final String? storedGen = _storage != null
          ? _storage!.read<String>(_keyGender)
          : _inMemoryStorage[_keyGender] as String?;
      if (storedGen != null) {
        if (storedGen == 'female' ||
            storedGen == CoachVoiceGender.female.name) {
          selectedVoiceGender.value = CoachVoiceGender.female;
        } else {
          selectedVoiceGender.value = CoachVoiceGender.male;
        }
      }

      final bool? storedMuted = _storage != null
          ? _storage!.read<bool>(_keyMuted)
          : _inMemoryStorage[_keyMuted] as bool?;
      if (storedMuted != null) {
        isMuted.value = storedMuted;
      }
    } catch (e) {
      debugPrint('[TtsService] Error loading stored settings: $e');
    }
  }

  void _saveSettings() {
    try {
      if (_storage != null) {
        _storage!.write(_keyVolume, voiceVolume.value);
        _storage!.write(_keySpeed, speechSpeed.value);
        _storage!.write(_keyGender, selectedVoiceGender.value.name);
        _storage!.write(_keyMuted, isMuted.value);

        if (_bestMaleVoice != null) {
          _storage!.write(_keyMaleVoiceName, _bestMaleVoice!['name'] ?? '');
          _storage!.write(_keyMaleVoiceLocale, _bestMaleVoice!['locale'] ?? '');
        }
        if (_bestFemaleVoice != null) {
          _storage!.write(_keyFemaleVoiceName, _bestFemaleVoice!['name'] ?? '');
          _storage!.write(_keyFemaleVoiceLocale, _bestFemaleVoice!['locale'] ?? '');
        }
      } else {
        _inMemoryStorage[_keyVolume] = voiceVolume.value;
        _inMemoryStorage[_keySpeed] = speechSpeed.value;
        _inMemoryStorage[_keyGender] = selectedVoiceGender.value.name;
        _inMemoryStorage[_keyMuted] = isMuted.value;

        if (_bestMaleVoice != null) {
          _inMemoryStorage[_keyMaleVoiceName] = _bestMaleVoice!['name'] ?? '';
          _inMemoryStorage[_keyMaleVoiceLocale] = _bestMaleVoice!['locale'] ?? '';
        }
        if (_bestFemaleVoice != null) {
          _inMemoryStorage[_keyFemaleVoiceName] = _bestFemaleVoice!['name'] ?? '';
          _inMemoryStorage[_keyFemaleVoiceLocale] = _bestFemaleVoice!['locale'] ?? '';
        }
      }
    } catch (e) {
      debugPrint('[TtsService] Error saving settings to storage: $e');
    }
  }

  void _setupTtsHandlers() {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }

    _flutterTts.setStartHandler(() {
      isPlaying.value = true;
      isPaused.value = false;
    });

    _flutterTts.setCompletionHandler(() {
      isPlaying.value = false;
      isPaused.value = false;
      currentlySpeakingId.value = null;
    });

    _flutterTts.setCancelHandler(() {
      isPlaying.value = false;
      isPaused.value = false;
      currentlySpeakingId.value = null;
    });

    _flutterTts.setErrorHandler((dynamic message) {
      debugPrint('[TtsService] TTS error: $message');
      isPlaying.value = false;
      isPaused.value = false;
      currentlySpeakingId.value = null;
    });
  }

  /// Discover available system voices dynamically and rank the best male/female options
  Future<void> _discoverAndSelectVoices() async {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      _fallbackVoiceSelection();
      return;
    }
    try {
      final dynamic rawVoices = await _flutterTts.getVoices;
      final List<Map<String, String>> parsed = [];

      if (rawVoices is List) {
        for (final item in rawVoices) {
          if (item is Map) {
            final name = item['name']?.toString() ?? '';
            final locale = (item['locale'] ?? item['language'])?.toString() ?? '';
            final gender = (item['gender'] ?? item['features'] ?? '')?.toString() ?? '';
            final identifier = item['identifier']?.toString() ?? '';

            if (name.isNotEmpty) {
              parsed.add({
                'name': name,
                'locale': locale,
                'gender': gender,
                'identifier': identifier,
              });
            }
          } else if (item is String && item.isNotEmpty) {
            parsed.add({
              'name': item,
              'locale': 'en-US',
              'gender': '',
              'identifier': item,
            });
          }
        }
      }

      availableVoices.assignAll(parsed);

      _bestMaleVoice = _findBestVoiceForGender(CoachVoiceGender.male, parsed);
      _bestFemaleVoice = _findBestVoiceForGender(CoachVoiceGender.female, parsed);

      // If one of the genders couldn't be strictly matched from the system list,
      // fallback to heuristic search or standard fallback
      if (_bestMaleVoice == null && parsed.isNotEmpty) {
        _bestMaleVoice = parsed.firstWhere(
          (v) => _isMaleVoice(v['gender'] ?? '', v['name'] ?? '', v['identifier'] ?? ''),
          orElse: () => parsed.first,
        );
      }
      if (_bestFemaleVoice == null && parsed.isNotEmpty) {
        _bestFemaleVoice = parsed.firstWhere(
          (v) => _isFemaleVoice(v['gender'] ?? '', v['name'] ?? '', v['identifier'] ?? ''),
          orElse: () => parsed.length > 1 ? parsed[1] : parsed.first,
        );
      }

      if (_bestMaleVoice == null || _bestFemaleVoice == null) {
        _fallbackVoiceSelection();
      } else {
        _updateActiveVoice();
      }
    } catch (e) {
      debugPrint('[TtsService] Voice detection unavailable (or running in test): $e');
      _fallbackVoiceSelection();
    }
  }

  void _fallbackVoiceSelection() {
    _bestMaleVoice ??= const {
      'name': 'Microsoft David Desktop',
      'locale': 'en-US',
      'gender': 'male',
    };
    _bestFemaleVoice ??= const {
      'name': 'Microsoft Zira Desktop',
      'locale': 'en-US',
      'gender': 'female',
    };
    if (availableVoices.isEmpty) {
      availableVoices.assignAll([_bestMaleVoice!, _bestFemaleVoice!]);
    }
    _updateActiveVoice();
  }

  void _updateActiveVoice() {
    activeVoice.value = (selectedVoiceGender.value == CoachVoiceGender.male)
        ? _bestMaleVoice
        : _bestFemaleVoice;
  }

  /// Public accessor for testing dynamic voice ranking
  Map<String, String>? findBestVoiceForGender(
    CoachVoiceGender gender,
    List<Map<String, String>> voices,
  ) =>
      _findBestVoiceForGender(gender, voices);

  /// Score and select the most human-like, natural voice for the target gender
  Map<String, String>? _findBestVoiceForGender(
    CoachVoiceGender gender,
    List<Map<String, String>> voices,
  ) {
    if (voices.isEmpty) return null;

    final isTargetMale = gender == CoachVoiceGender.male;
    Map<String, String>? bestMatch;
    int highestScore = -99999;

    for (final voice in voices) {
      final name = (voice['name'] ?? '').toLowerCase();
      final locale = (voice['locale'] ?? '').toLowerCase();
      final voiceGender = (voice['gender'] ?? '').toLowerCase();
      final identifier = (voice['identifier'] ?? '').toLowerCase();

      final voiceIsMale = _isMaleVoice(voiceGender, name, identifier);
      final voiceIsFemale = _isFemaleVoice(voiceGender, name, identifier);

      final matchesGender = isTargetMale ? voiceIsMale : voiceIsFemale;
      final conflictsGender = isTargetMale ? voiceIsFemale : voiceIsMale;

      if (conflictsGender && !matchesGender) {
        continue;
      }

      int score = 0;

      // 1. Gender Match Score
      if (matchesGender) {
        score += 100;
      } else {
        score += 20; // Fallback neutral voice
      }

      // 2. Language / Accent Match Score
      if (locale == 'en-us' || locale.startsWith('en_us')) {
        score += 90;
      } else if (locale == 'en-gb' || locale.startsWith('en_gb')) {
        score += 70;
      } else if (locale.startsWith('en')) {
        score += 60;
      } else if (locale.isEmpty) {
        score += 10;
      } else {
        score -= 150; // Non-English penalty
      }

      // 3. Natural / Neural / Human-Like Indicators
      if (name.contains('natural') || identifier.contains('natural')) {
        score += 150;
      }
      if (name.contains('neural') || identifier.contains('neural')) {
        score += 150;
      }
      if (name.contains('online') || identifier.contains('online')) {
        score += 100;
      }
      if (name.contains('premium') || identifier.contains('premium') ||
          name.contains('enhanced') || identifier.contains('enhanced')) {
        score += 100;
      }
      if (name.contains('wavenet') || identifier.contains('wavenet')) {
        score += 90;
      }
      if (name.contains('network') || identifier.contains('network')) {
        score += 60;
      }

      // 4. Recognized high-fidelity voice personas
      if (isTargetMale) {
        if (name.contains('guy') ||
            name.contains('christopher') ||
            name.contains('james') ||
            name.contains('david') ||
            name.contains('mark') ||
            name.contains('alex') ||
            name.contains('daniel') ||
            name.contains('george') ||
            name.contains('oliver')) {
          score += 45;
        }
      } else {
        if (name.contains('jenny') ||
            name.contains('aria') ||
            name.contains('sophia') ||
            name.contains('samantha') ||
            name.contains('zira') ||
            name.contains('ava') ||
            name.contains('victoria') ||
            name.contains('karen') ||
            name.contains('hazel')) {
          score += 45;
        }
      }

      // 5. Low-quality or legacy robotic voice penalty
      if (name.contains('compact') ||
          identifier.contains('compact') ||
          name.contains('espeak') ||
          name.contains('sample')) {
        score -= 80;
      }

      if (score > highestScore) {
        highestScore = score;
        bestMatch = voice;
      }
    }

    return bestMatch;
  }

  bool _isMaleVoice(String gender, String name, String identifier) {
    final g = gender.toLowerCase();
    if (g == 'male' || g == '1' || g.contains('gender=male') || g.contains('[male]')) {
      return true;
    }
    if (g == 'female' || g == '2' || g.contains('gender=female') || g.contains('[female]')) {
      return false;
    }

    final combined = '$name $identifier'.toLowerCase();
    const maleTokens = [
      'male',
      'david',
      'mark',
      'guy',
      'christopher',
      'james',
      'alex',
      'daniel',
      'george',
      'oliver',
      'ryan',
      'richard',
      'steven',
      'tom',
      'brian',
      'fred',
      'aaron',
      'rishi',
      'arthur',
      'gordon',
      '#male',
      '-male',
      '_male',
      'sfg#male',
      'iom',
      'iol',
      'wavenet-b',
      'wavenet-d',
      'wavenet-i',
      'wavenet-j',
      'standard-b',
      'standard-d',
      'standard-i',
      'standard-j',
      'neural2-d',
      'neural2-i',
      'neural2-j',
    ];
    return maleTokens.any((token) => combined.contains(token));
  }

  bool _isFemaleVoice(String gender, String name, String identifier) {
    final g = gender.toLowerCase();
    if (g == 'female' || g == '2' || g.contains('gender=female') || g.contains('[female]')) {
      return true;
    }
    if (g == 'male' || g == '1' || g.contains('gender=male') || g.contains('[male]')) {
      return false;
    }

    final combined = '$name $identifier'.toLowerCase();
    const femaleTokens = [
      'female',
      'zira',
      'jenny',
      'aria',
      'sophia',
      'samantha',
      'ava',
      'victoria',
      'karen',
      'susan',
      'linda',
      'catherine',
      'hazel',
      'heera',
      'eva',
      'sara',
      'sarah',
      'emma',
      'nicky',
      'moira',
      'tessa',
      '#female',
      '-female',
      '_female',
      'tpd#female',
      'sfg',
      'tpd',
      'tpc',
      'wavenet-a',
      'wavenet-c',
      'wavenet-e',
      'wavenet-f',
      'wavenet-g',
      'wavenet-h',
      'standard-a',
      'standard-c',
      'standard-e',
      'standard-f',
      'standard-g',
      'standard-h',
      'neural2-a',
      'neural2-c',
      'neural2-e',
      'neural2-f',
    ];
    return femaleTokens.any((token) => combined.contains(token));
  }

  // --- Core Speech Actions ---

  /// Speaks text aloud, applying current or provided settings automatically
  Future<void> speak(
    String text, {
    String? utteranceId,
    CoachVoiceGender? gender,
    double? volume,
    double? speed,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;

    // Gracefully interrupt any ongoing speech
    await stop();

    final targetGender = gender ?? selectedVoiceGender.value;
    final effectiveVolume = isMuted.value ? 0.0 : (volume ?? voiceVolume.value);
    final effectiveSpeed = speed ?? speechSpeed.value;

    currentlySpeakingId.value = utteranceId;
    isPlaying.value = true;
    isPaused.value = false;

    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      _startMockFallback(cleanText, effectiveSpeed);
      return;
    }

    try {
      // 1. Configure speed & volume
      final rate = (effectiveSpeed * 0.5).clamp(0.1, 1.0);
      await _flutterTts.setSpeechRate(rate);
      await _flutterTts.setVolume(effectiveVolume.clamp(0.0, 1.0));

      final voice = (targetGender == CoachVoiceGender.male)
          ? _bestMaleVoice
          : _bestFemaleVoice;

      final targetLocale = voice?['locale'] ?? 'en-US';

      // 2. Set language BEFORE setting voice
      // (CRITICAL: On Windows SAPI and Android, setLanguage iterates through all installed voices
      // and resets the voice to the locale default/last voice. Therefore, setLanguage must ALWAYS
      // precede setVoice to avoid destroying the chosen male/female voice selection.)
      try {
        await _flutterTts.setLanguage(targetLocale);
      } catch (e) {
        debugPrint('[TtsService] setLanguage note: $e');
      }

      // 3. Set the specific male/female voice actor
      if (voice != null &&
          voice['name'] != null &&
          voice['name']!.isNotEmpty) {
        final voiceMap = <String, String>{
          'name': voice['name']!,
          'locale': targetLocale,
        };
        try {
          await _flutterTts.setVoice(voiceMap);
        } catch (e) {
          debugPrint('[TtsService] setVoice note: $e');
        }
      }

      // 4. Distinct Pitch Modulation per Gender:
      // Male = 0.88 (masculine, calm, resonant pitch)
      // Female = 1.18 (feminine, bright, articulate pitch)
      // This ensures that even if a device or OS platform only possesses a single installed voice
      // engine, the male and female voices remain immediately and unmistakably distinct.
      final targetPitch =
          (targetGender == CoachVoiceGender.female) ? 1.18 : 0.88;
      await _flutterTts.setPitch(targetPitch);

      await _flutterTts.speak(cleanText);
    } catch (e) {
      debugPrint('[TtsService] speak error (or test runtime): $e');
      _startMockFallback(cleanText, effectiveSpeed);
    }
  }

  void _startMockFallback(String text, double speed) {
    if (kDebugMode ||
        Platform.environment.containsKey('FLUTTER_TEST')) {
      _mockFallbackTimer?.cancel();
      final wordCount = text.split(RegExp(r'\s+')).length;
      final durationMs =
          ((wordCount * 250) / speed).clamp(600, 3500).toInt();
      _mockFallbackTimer = Timer(Duration(milliseconds: durationMs), () {
        isPlaying.value = false;
        currentlySpeakingId.value = null;
      });
    } else {
      isPlaying.value = false;
      currentlySpeakingId.value = null;
    }
  }

  /// Stops TTS speech immediately
  Future<void> stop() async {
    _mockFallbackTimer?.cancel();
    _mockFallbackTimer = null;

    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      isPlaying.value = false;
      isPaused.value = false;
      currentlySpeakingId.value = null;
      return;
    }

    try {
      await _flutterTts.stop();
    } catch (e) {
      debugPrint('[TtsService] stop error: $e');
    }

    isPlaying.value = false;
    isPaused.value = false;
    currentlySpeakingId.value = null;
  }

  // --- Setting Mutators ---

  void setVoiceGender(CoachVoiceGender gender) {
    selectedVoiceGender.value = gender;
    _updateActiveVoice();
    _saveSettings();
  }

  void setVolume(double value) {
    voiceVolume.value = value.clamp(0.0, 1.0);
    if (isMuted.value && value > 0) {
      isMuted.value = false;
    }
    _saveSettings();
  }

  void setSpeechSpeed(double value) {
    speechSpeed.value = double.parse(value.clamp(0.5, 2.0).toStringAsFixed(2));
    _saveSettings();
  }

  void toggleMute() {
    isMuted.value = !isMuted.value;
    _saveSettings();
  }

  void resetDefaults() {
    selectedVoiceGender.value = CoachVoiceGender.male;
    voiceVolume.value = 0.80;
    speechSpeed.value = 1.0;
    isMuted.value = false;
    stop();
    _updateActiveVoice();
    _saveSettings();
  }

  @override
  void onClose() {
    _mockFallbackTimer?.cancel();
    stop();
    super.onClose();
  }
}
