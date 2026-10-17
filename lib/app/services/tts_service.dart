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
  final Map<String, dynamic> _inMemoryStorage = {};

  final RxBool isPlaying = false.obs;
  final RxBool isPaused = false.obs;
  final RxnString currentlySpeakingId = RxnString();

  final Rx<CoachVoiceGender> selectedVoiceGender = CoachVoiceGender.male.obs;
  final RxDouble voiceVolume = 0.80.obs;
  final RxDouble speechSpeed = 1.0.obs;
  final RxBool isMuted = false.obs;

  final RxList<Map<String, String>> availableVoices =
      <Map<String, String>>[].obs;
  final Rxn<Map<String, String>> activeVoice = Rxn<Map<String, String>>();

  Map<String, String>? _bestMaleVoice;
  Map<String, String>? _bestFemaleVoice;
  Timer? _mockFallbackTimer;

  static const _keyVolume = 'tts_voice_volume';
  static const _keySpeed = 'tts_speech_speed';
  static const _keyGender = 'tts_selected_gender';
  static const _keyMuted = 'tts_is_muted';
  static const _keyMaleVoiceName = 'tts_male_voice_name';
  static const _keyMaleVoiceLocale = 'tts_male_voice_locale';
  static const _keyFemaleVoiceName = 'tts_female_voice_name';
  static const _keyFemaleVoiceLocale = 'tts_female_voice_locale';

  static const _defaultMaleVoice = {
    'name': 'Microsoft David Desktop',
    'locale': 'en-US',
    'gender': 'male',
  };
  static const _defaultFemaleVoice = {
    'name': 'Microsoft Zira Desktop',
    'locale': 'en-US',
    'gender': 'female',
  };

  static final _malePersonas =
  'guy christopher james david mark alex daniel george oliver'.split(' ');
  static final _femalePersonas =
  'jenny aria sophia samantha zira ava victoria karen hazel'.split(' ');

  static final _maleTokens =
  'male david mark guy christopher james alex daniel george oliver ryan richard steven tom brian fred aaron rishi arthur gordon #male -male _male sfg#male iom iol wavenet-b wavenet-d wavenet-i wavenet-j standard-b standard-d standard-i standard-j neural2-d neural2-i neural2-j'
      .split(' ');

  static final _femaleTokens =
  'female zira jenny aria sophia samantha ava victoria karen susan linda catherine hazel heera eva sara sarah emma nicky moira tessa #female -female _female tpd#female sfg tpd tpc wavenet-a wavenet-c wavenet-e wavenet-f wavenet-g wavenet-h standard-a standard-c standard-e standard-f standard-g standard-h neural2-a neural2-c neural2-e neural2-f'
      .split(' ');

  String? get bestMaleVoiceName => _bestMaleVoice?['name'];
  String? get bestFemaleVoiceName => _bestFemaleVoice?['name'];
  Map<String, String>? get bestMaleVoice => _bestMaleVoice;
  Map<String, String>? get bestFemaleVoice => _bestFemaleVoice;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<TtsService> init() async {
    _initBase();
    await _discoverAndSelectVoices();
    return this;
  }

  void initSync() {
    _initBase();
    _discoverAndSelectVoices();
  }

  void _initBase() {
    if (!_isTestEnv) {
      try {
        _storage = GetStorage();
      } catch (e) {
        debugPrint('[TtsService] GetStorage fallback: $e');
      }
    }
    _loadSettings();
    if (!_isTestEnv) {
      _flutterTts.setStartHandler(() {
        isPlaying.value = true;
        isPaused.value = false;
      });
      _flutterTts.setCompletionHandler(_resetPlaybackState);
      _flutterTts.setCancelHandler(_resetPlaybackState);
      _flutterTts.setErrorHandler((dynamic msg) {
        debugPrint('[TtsService] TTS error: $msg');
        _resetPlaybackState();
      });
    }
  }

  T? _read<T>(String key) =>
      _storage != null ? _storage!.read<T>(key) : _inMemoryStorage[key] as T?;

  void _write(String key, dynamic value) => _storage != null
      ? _storage!.write(key, value)
      : _inMemoryStorage[key] = value;

  void _loadSettings() {
    try {
      final vol = _read<double>(_keyVolume);
      if (vol != null) voiceVolume.value = vol.clamp(0.0, 1.0);

      final spd = _read<double>(_keySpeed);
      if (spd != null) speechSpeed.value = spd.clamp(0.5, 2.0);

      final gen = _read<String>(_keyGender);
      if (gen != null) {
        selectedVoiceGender.value = gen == CoachVoiceGender.female.name
            ? CoachVoiceGender.female
            : CoachVoiceGender.male;
      }

      final muted = _read<bool>(_keyMuted);
      if (muted != null) isMuted.value = muted;
    } catch (e) {
      debugPrint('[TtsService] Error loading stored settings: $e');
    }
  }

  void _saveSettings() {
    try {
      _write(_keyVolume, voiceVolume.value);
      _write(_keySpeed, speechSpeed.value);
      _write(_keyGender, selectedVoiceGender.value.name);
      _write(_keyMuted, isMuted.value);
      if (_bestMaleVoice != null) {
        _write(_keyMaleVoiceName, _bestMaleVoice!['name'] ?? '');
        _write(_keyMaleVoiceLocale, _bestMaleVoice!['locale'] ?? '');
      }
      if (_bestFemaleVoice != null) {
        _write(_keyFemaleVoiceName, _bestFemaleVoice!['name'] ?? '');
        _write(_keyFemaleVoiceLocale, _bestFemaleVoice!['locale'] ?? '');
      }
    } catch (e) {
      debugPrint('[TtsService] Error saving settings to storage: $e');
    }
  }

  void _resetPlaybackState() {
    isPlaying.value = false;
    isPaused.value = false;
    currentlySpeakingId.value = null;
  }

  Map<String, String>? _parseVoiceItem(dynamic item) {
    if (item is Map) {
      final name = item['name']?.toString() ?? '';
      if (name.isEmpty) return null;
      return {
        'name': name,
        'locale': (item['locale'] ?? item['language'])?.toString() ?? '',
        'gender': (item['gender'] ?? item['features'] ?? '')?.toString() ?? '',
        'identifier': item['identifier']?.toString() ?? '',
      };
    }
    if (item is String && item.isNotEmpty) {
      return {
        'name': item,
        'locale': 'en-US',
        'gender': '',
        'identifier': item,
      };
    }
    return null;
  }

  Future<void> _discoverAndSelectVoices() async {
    if (!_isTestEnv) {
      try {
        final rawVoices = await _flutterTts.getVoices;
        if (rawVoices is List) {
          final parsed = rawVoices
              .map(_parseVoiceItem)
              .whereType<Map<String, String>>()
              .toList();
          availableVoices.assignAll(parsed);
          _bestMaleVoice = findBestVoiceForGender(CoachVoiceGender.male, parsed);
          _bestFemaleVoice =
              findBestVoiceForGender(CoachVoiceGender.female, parsed);

          if (parsed.isNotEmpty) {
            _bestMaleVoice ??= parsed.firstWhere(
                  (v) => _isVoiceOfGender(v, isMale: true),
              orElse: () => parsed.first,
            );
            _bestFemaleVoice ??= parsed.firstWhere(
                  (v) => _isVoiceOfGender(v, isMale: false),
              orElse: () => parsed.length > 1 ? parsed[1] : parsed.first,
            );
          }
        }
      } catch (e) {
        debugPrint('[TtsService] Voice detection unavailable: $e');
      }
    }
    _bestMaleVoice ??= _defaultMaleVoice;
    _bestFemaleVoice ??= _defaultFemaleVoice;
    if (availableVoices.isEmpty) {
      availableVoices.assignAll([_bestMaleVoice!, _bestFemaleVoice!]);
    }
    _updateActiveVoice();
  }

  void _updateActiveVoice() {
    activeVoice.value = selectedVoiceGender.value == CoachVoiceGender.male
        ? _bestMaleVoice
        : _bestFemaleVoice;
  }

  Map<String, String>? findBestVoiceForGender(
      CoachVoiceGender gender,
      List<Map<String, String>> voices,
      ) {
    if (voices.isEmpty) return null;

    final isTargetMale = gender == CoachVoiceGender.male;
    Map<String, String>? bestMatch;
    int highestScore = -99999;

    for (final voice in voices) {
      final matchesGender = _isVoiceOfGender(voice, isMale: isTargetMale);
      if (_isVoiceOfGender(voice, isMale: !isTargetMale) && !matchesGender) {
        continue;
      }

      final name = (voice['name'] ?? '').toLowerCase();
      final locale = (voice['locale'] ?? '').toLowerCase();
      final identifier = (voice['identifier'] ?? '').toLowerCase();
      bool hasTag(String t) => name.contains(t) || identifier.contains(t);

      int score = matchesGender ? 100 : 20;

      if (locale == 'en-us' || locale.startsWith('en_us')) {
        score += 90;
      } else if (locale == 'en-gb' || locale.startsWith('en_gb')) {
        score += 70;
      } else if (locale.startsWith('en')) {
        score += 60;
      } else {
        score += locale.isEmpty ? 10 : -150;
      }

      if (hasTag('natural')) score += 150;
      if (hasTag('neural')) score += 150;
      if (hasTag('online')) score += 100;
      if (hasTag('premium') || hasTag('enhanced')) score += 100;
      if (hasTag('wavenet')) score += 90;
      if (hasTag('network')) score += 60;

      if ((isTargetMale ? _malePersonas : _femalePersonas).any(name.contains)) {
        score += 45;
      }
      if (hasTag('compact') ||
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

  bool _isExplicitGender(String g, String gender, String code) =>
      g == gender ||
          g == code ||
          g.contains('gender=$gender') ||
          g.contains('[$gender]');

  bool _isVoiceOfGender(Map<String, String> v, {required bool isMale}) {
    final g = (v['gender'] ?? '').toLowerCase();
    if (_isExplicitGender(g, 'male', '1')) return isMale;
    if (_isExplicitGender(g, 'female', '2')) return !isMale;
    final combined = '${v['name']} ${v['identifier']}'.toLowerCase();
    return (isMale ? _maleTokens : _femaleTokens).any(combined.contains);
  }

  Future<void> speak(
      String text, {
        String? utteranceId,
        CoachVoiceGender? gender,
        double? volume,
        double? speed,
      }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;

    await stop();

    final targetGender = gender ?? selectedVoiceGender.value;
    final effectiveVolume = isMuted.value ? 0.0 : (volume ?? voiceVolume.value);
    final effectiveSpeed = speed ?? speechSpeed.value;

    currentlySpeakingId.value = utteranceId;
    isPlaying.value = true;
    isPaused.value = false;

    if (_isTestEnv) {
      _startMockFallback(cleanText, effectiveSpeed);
      return;
    }

    try {
      await _flutterTts.setSpeechRate((effectiveSpeed * 0.5).clamp(0.1, 1.0));
      await _flutterTts.setVolume(effectiveVolume.clamp(0.0, 1.0));

      final voice = targetGender == CoachVoiceGender.male
          ? _bestMaleVoice
          : _bestFemaleVoice;
      final targetLocale = voice?['locale'] ?? 'en-US';

      try {
        await _flutterTts.setLanguage(targetLocale);
      } catch (e) {
        debugPrint('[TtsService] setLanguage note: $e');
      }

      final voiceName = voice?['name'];
      if (voiceName != null && voiceName.isNotEmpty) {
        try {
          await _flutterTts.setVoice({
            'name': voiceName,
            'locale': targetLocale,
          });
        } catch (e) {
          debugPrint('[TtsService] setVoice note: $e');
        }
      }

      await _flutterTts.setPitch(
        targetGender == CoachVoiceGender.female ? 1.18 : 0.88,
      );
      await _flutterTts.speak(cleanText);
    } catch (e) {
      debugPrint('[TtsService] speak error (or test runtime): $e');
      _startMockFallback(cleanText, effectiveSpeed);
    }
  }

  void _startMockFallback(String text, double speed) {
    if (kDebugMode || _isTestEnv) {
      _mockFallbackTimer?.cancel();
      final wordCount = text.split(RegExp(r'\s+')).length;
      final durationMs = ((wordCount * 250) / speed).clamp(600, 3500).toInt();
      _mockFallbackTimer = Timer(
        Duration(milliseconds: durationMs),
        _resetPlaybackState,
      );
    } else {
      _resetPlaybackState();
    }
  }

  Future<void> stop() async {
    _mockFallbackTimer?.cancel();
    _mockFallbackTimer = null;
    if (!_isTestEnv) {
      try {
        await _flutterTts.stop();
      } catch (e) {
        debugPrint('[TtsService] stop error: $e');
      }
    }
    _resetPlaybackState();
  }

  void setVoiceGender(CoachVoiceGender gender) {
    selectedVoiceGender.value = gender;
    _updateActiveVoice();
    _saveSettings();
  }

  void setVolume(double value) {
    voiceVolume.value = value.clamp(0.0, 1.0);
    if (isMuted.value && value > 0) isMuted.value = false;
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