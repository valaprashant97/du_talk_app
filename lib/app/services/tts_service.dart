import 'dart:async';
import 'dart:io' show Platform, Process;
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../data/enums/practice_enums.dart';

/// Preprocessor that refines raw text into clean, human-like spoken English.
///
/// Strips markdown artifacts, expands conversational abbreviations, clarifies
/// technical acronyms and numbers, and normalizes punctuation cadence to ensure
/// clear, articulate, and natural pronunciation on desktop TTS engines.
class TtsSpeechPreprocessor {
  /// Transforms [rawText] into clear, human-like speech.
  static String prepareForSpeech(String rawText) {
    if (rawText.trim().isEmpty) return '';

    String text = rawText;

    // 1. Remove Markdown code blocks & inline code backticks
    text = text.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
    text = text.replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m[1]!);

    // 2. Remove Markdown emphasis: **bold**, __bold__, *italic*, _italic_, ~~strikethrough~~
    text = text.replaceAllMapped(RegExp(r'\*\*([^*]+)\*\*'), (m) => m[1]!);
    text = text.replaceAllMapped(RegExp(r'__([^_]+)__'), (m) => m[1]!);
    text = text.replaceAllMapped(
        RegExp(r'(?<!\w)\*([^*]+)\*(?!\w)'), (m) => m[1]!);
    text = text.replaceAllMapped(
        RegExp(r'(?<!\w)_([^_]+)_(?!\w)'), (m) => m[1]!);
    text = text.replaceAllMapped(RegExp(r'~~([^~]+)~~'), (m) => m[1]!);

    // 3. Remove Markdown headings, blockquotes, and convert list bullets to pauses
    text = text.replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '');
    text = text.replaceAll(RegExp(r'^\s*>\s+', multiLine: true), '');
    text = text.replaceAll(RegExp(r'^\s*[-*+]\s+', multiLine: true), ', ');
    text = text.replaceAll(RegExp(r'^\s*\d+\.\s+', multiLine: true), ', ');

    // 4. Markdown links: [anchor](url) -> anchor; remove bare URLs
    text = text.replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m[1]!);
    text = text.replaceAll(RegExp(r'https?:\/\/\S+'), 'link');

    // 5. DuTalk application and interview terminology pronunciation rules
    text = text.replaceAll(
        RegExp(r'\bdu_talk_app\b', caseSensitive: false), 'DuTalk app');
    text = text.replaceAll(RegExp(r'\bDuTalk\b'), 'Du Talk');
    text = text.replaceAll(RegExp(r'\bBLoC\b', caseSensitive: false), 'Block');
    text = text.replaceAll(RegExp(r'\bGetX\b', caseSensitive: false), 'Get X');
    text = text.replaceAll(RegExp(r'\bUI\b'), 'U I');
    text = text.replaceAll(RegExp(r'\bUX\b'), 'U X');
    text = text.replaceAll(RegExp(r'\bAI\b'), 'A I');
    text = text.replaceAll(RegExp(r'\bAPI\b'), 'A P I');
    text = text.replaceAll(RegExp(r'\bAPIs\b'), 'A P Is');
    text = text.replaceAll(RegExp(r'\bTTS\b'), 'T T S');
    text = text.replaceAll(RegExp(r'\bSTT\b'), 'S T T');
    text = text.replaceAll(RegExp(r'\bCEFR\b'), 'C E F R');

    // 6. Conversational abbreviation expansions for fluid human reading
    text = text.replaceAll(
        RegExp(r'\be\.g\.,?\s*', caseSensitive: false), 'for example, ');
    text = text.replaceAll(
        RegExp(r'\bi\.e\.,?\s*', caseSensitive: false), 'that is, ');
    text = text.replaceAll(RegExp(r'\betc\.?\b', caseSensitive: false), 'etcetera');
    text = text.replaceAll(RegExp(r'\bvs\.?\b', caseSensitive: false), 'versus');
    text = text.replaceAll(
        RegExp(r'\bapprox\.?\b', caseSensitive: false), 'approximately');
    text = text.replaceAll(
        RegExp(r'\bwpm\b', caseSensitive: false), 'words per minute');
    text = text.replaceAll(RegExp(r'\bWPM\b'), 'words per minute');
    text = text.replaceAll(RegExp(r'\bmins?\.\b', caseSensitive: false), 'minutes');
    text = text.replaceAll(RegExp(r'\bsecs?\.\b', caseSensitive: false), 'seconds');
    text = text.replaceAll(RegExp(r'\bhrs?\.\b', caseSensitive: false), 'hours');

    // Number abbreviations and metrics
    text = text.replaceAllMapped(
        RegExp(r'\b[Nn]o\.\s*(\d+)\b'), (m) => 'Number ${m[1]}');
    text = text.replaceAllMapped(
        RegExp(r'\b[Qq](\d+)\b'), (m) => 'Question ${m[1]}');
    text = text.replaceAllMapped(
        RegExp(r'(\d+)\s*%'), (m) => '${m[1]} percent');
    text = text.replaceAllMapped(
        RegExp(r'(\d+)\s*\/\s*(\d+)'), (m) => '${m[1]} out of ${m[2]}');
    text = text.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)\s*x\b', caseSensitive: false),
        (m) => '${m[1]} times');

    // 7. Punctuation & prosody cadence (human breath and pausing)
    // Convert em-dashes and en-dashes to gentle conversational comma pauses
    text = text.replaceAll(RegExp(r'\s*[—–]\s*'), ', ');

    // Normalize ellipses to a single comma pause
    text = text.replaceAll(RegExp(r'\.{3,}'), ', ');

    // Normalize clustered exclamation/question marks for smooth intonation
    text = text.replaceAll(RegExp(r'!{2,}'), '!');
    text = text.replaceAll(RegExp(r'\?{2,}'), '?');
    text = text.replaceAll(RegExp(r'!\?|\?!'), '?');

    // Strip characters that cause TTS engines to hesitate or speak punctuation aloud
    text = text.replaceAll(RegExp(r'[\/\\#@^&*~|<>{}]'), ' ');

    // Collapse multiple whitespace
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();

    // Clean trailing commas, semicolons, or colons at the end of text
    text = text.replaceAll(RegExp(r'[,;:\s]+$'), '').trim();

    // Ensure sentence ending punctuation for natural vocal pitch closure
    if (text.isNotEmpty && !RegExp(r'[.!?]$').hasMatch(text)) {
      text = '$text.';
    }

    return text;
  }
}

/// Native Linux desktop TTS engine for systems without flutter_tts platform binaries.
///
/// Automatically inspects available system TTS engines (`spd-say`, `espeak-ng`, `espeak`)
/// and maps male and female voice personas with calibrated formants, rate, and pitch.
class _LinuxSpeechEngine {
  Process? _activeProcess;
  bool _hasSpdSay = false;
  bool _hasEspeakNg = false;
  bool _hasEspeak = false;
  bool _checkedTools = false;

  Future<void> init() async {
    if (_checkedTools) return;
    _checkedTools = true;
    _hasSpdSay = await _commandExists('spd-say');
    _hasEspeakNg = await _commandExists('espeak-ng');
    _hasEspeak = await _commandExists('espeak');
  }

  Future<bool> _commandExists(String cmd) async {
    try {
      final res = await Process.run('which', [cmd]);
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  List<Map<String, String>> getAvailableVoices() {
    return [
      {
        'name': 'Linux Speech Dispatcher (Male 2 - Resonant)',
        'locale': 'en-US',
        'gender': 'male',
        'identifier': 'linux_male_resonant',
      },
      {
        'name': 'Linux Speech Dispatcher (Female 2 - Articulate)',
        'locale': 'en-US',
        'gender': 'female',
        'identifier': 'linux_female_articulate',
      },
    ];
  }

  Future<void> speak(
    String text, {
    required CoachVoiceGender gender,
    required double volume,
    required double speed,
    required VoidCallback onStart,
    required VoidCallback onComplete,
  }) async {
    await stop();
    await init();

    onStart();

    try {
      final isMale = gender == CoachVoiceGender.male;

      if (_hasSpdSay) {
        // Speech Dispatcher: male2 provides a warm conversational baritone;
        // female2 provides a clear, articulate female voice.
        final voiceType = isMale ? 'male2' : 'female2';
        final spdRate = ((speed - 1.0) * 80).clamp(-100, 100).toInt();
        final spdPitch = isMale ? -4 : 4;
        final spdVolume = ((volume * 200) - 100).clamp(-100, 100).toInt();

        final process = await Process.start('spd-say', [
          '-t',
          voiceType,
          '-r',
          '$spdRate',
          '-p',
          '$spdPitch',
          '-i',
          '$spdVolume',
          '-w',
          text,
        ]);
        _activeProcess = process;
        await process.exitCode;
      } else if (_hasEspeakNg || _hasEspeak) {
        // Formant-tuned voices:
        // +m3 gives deeper resonant chest acoustics, eliminating metallic buzz.
        // +f3 gives articulate, crisp female acoustics without harsh sibilance.
        final cmd = _hasEspeakNg ? 'espeak-ng' : 'espeak';
        final voiceVariant = isMale ? 'en-us+m3' : 'en-us+f3';
        final wpm = (155 * speed).clamp(80, 260).toInt();
        final pitch = isMale ? 48 : 62;
        final amp = (volume * 100).clamp(0, 100).toInt();

        final process = await Process.start(cmd, [
          '-v',
          voiceVariant,
          '-s',
          '$wpm',
          '-p',
          '$pitch',
          '-a',
          '$amp',
          text,
        ]);
        _activeProcess = process;
        await process.exitCode;
      } else {
        // Fallback simulated duration when no Linux CLI TTS tool is installed
        final wordCount = text.split(RegExp(r'\s+')).length;
        final durationMs =
            ((wordCount * 250) / speed).clamp(600, 4000).toInt();
        await Future.delayed(Duration(milliseconds: durationMs));
      }
    } catch (e) {
      debugPrint('[_LinuxSpeechEngine] Error during speech: $e');
    } finally {
      _activeProcess = null;
      onComplete();
    }
  }

  Future<void> stop() async {
    if (_activeProcess != null) {
      try {
        _activeProcess!.kill();
      } catch (_) {}
      _activeProcess = null;
    }
    if (_hasSpdSay) {
      try {
        await Process.run('spd-say', ['-C']);
      } catch (_) {}
    }
  }
}

class _QueuedUtterance {
  final String text;
  final String? utteranceId;
  final CoachVoiceGender gender;
  final double volume;
  final double speed;

  const _QueuedUtterance({
    required this.text,
    this.utteranceId,
    required this.gender,
    required this.volume,
    required this.speed,
  });
}

class TtsService extends GetxService {
  static TtsService get to => Get.find<TtsService>();

  final FlutterTts _flutterTts = FlutterTts();
  final _LinuxSpeechEngine _linuxSpeechEngine = _LinuxSpeechEngine();
  GetStorage? _storage;
  final Map<String, dynamic> _inMemoryStorage = {};

  final RxBool isPlaying = false.obs;
  final RxBool isPaused = false.obs;
  final RxnString currentlySpeakingId = RxnString();
  final Rxn<DateTime> lastPlaybackCompletedAt = Rxn<DateTime>();
  final RxnString lastPlaybackCompletedUtteranceId = RxnString();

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
  int _speechGeneration = 0;
  final List<_QueuedUtterance> _speechQueue = <_QueuedUtterance>[];
  bool _isQueueBusy = false;
  int get pendingQueueLength => _speechQueue.length;

  static const _keyVolume = 'tts_voice_volume';
  static const _keySpeed = 'tts_speech_speed';
  static const _keyGender = 'tts_selected_gender';
  static const _keyMuted = 'tts_is_muted';
  static const _keyMaleVoiceName = 'tts_male_voice_name';
  static const _keyMaleVoiceLocale = 'tts_male_voice_locale';
  static const _keyFemaleVoiceName = 'tts_female_voice_name';
  static const _keyFemaleVoiceLocale = 'tts_female_voice_locale';

  static Map<String, String> get _defaultMaleVoice {
    if (!kIsWeb && Platform.isMacOS) {
      return const {
        'name': 'Alex',
        'locale': 'en-US',
        'gender': 'male',
        'identifier': 'com.apple.speech.synthesis.voice.Alex',
      };
    }
    if (!kIsWeb && Platform.isLinux) {
      return const {
        'name': 'Linux Speech Dispatcher (Male 2 - Resonant)',
        'locale': 'en-US',
        'gender': 'male',
        'identifier': 'linux_male',
      };
    }
    return const {
      'name': 'Microsoft Mark',
      'locale': 'en-US',
      'gender': 'male',
      'identifier': 'MSTTS_V110_enUS_MarkM',
    };
  }

  static Map<String, String> get _defaultFemaleVoice {
    if (!kIsWeb && Platform.isMacOS) {
      return const {
        'name': 'Samantha',
        'locale': 'en-US',
        'gender': 'female',
        'identifier': 'com.apple.voice.compact.en-US.Samantha',
      };
    }
    if (!kIsWeb && Platform.isLinux) {
      return const {
        'name': 'Linux Speech Dispatcher (Female 2 - Articulate)',
        'locale': 'en-US',
        'gender': 'female',
        'identifier': 'linux_female',
      };
    }
    return const {
      'name': 'Microsoft Zira',
      'locale': 'en-US',
      'gender': 'female',
      'identifier': 'MSTTS_V110_enUS_ZiraM',
    };
  }

  static final _maleTokens =
      'male david mark guy christopher james alex daniel george oliver ryan eric richard steven tom brian fred aaron rishi arthur gordon evan nathan steffan #male -male _male sfg#male iom iol wavenet-b wavenet-d wavenet-i wavenet-j standard-b standard-d standard-i standard-j neural2-d neural2-i neural2-j'
          .split(' ');

  static final _femaleTokens =
      'female zira jenny aria sophia samantha ava zoe allison victoria karen susan linda catherine hazel heera eva sara sarah emma sonia libby nicky moira tessa #female -female _female tpd#female sfg tpd tpc wavenet-a wavenet-c wavenet-e wavenet-f wavenet-g wavenet-h standard-a standard-c standard-e standard-f standard-g standard-h neural2-a neural2-c neural2-e neural2-f'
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
    if (!_isTestEnv && (!Platform.isLinux)) {
      _flutterTts.setStartHandler(() {
        isPlaying.value = true;
        isPaused.value = false;
      });
      _flutterTts.setCompletionHandler(_handleUtteranceCompleted);
      _flutterTts.setCancelHandler(_resetPlaybackState);
      _flutterTts.setErrorHandler((dynamic msg) {
        debugPrint('[TtsService] TTS error: $msg');
        _handleUtteranceCompleted();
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
    _isQueueBusy = false;
    currentlySpeakingId.value = null;
  }

  void _completePlaybackSession() {
    final completedId = currentlySpeakingId.value;
    _resetPlaybackState();
    lastPlaybackCompletedUtteranceId.value = completedId;
    lastPlaybackCompletedAt.value = DateTime.now();
  }

  void _handleUtteranceCompleted() {
    if (_speechQueue.isNotEmpty) {
      final next = _speechQueue.removeAt(0);
      _speakItem(next, _speechGeneration);
      return;
    }
    _completePlaybackSession();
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
        'quality': item['quality']?.toString() ?? '',
      };
    }
    if (item is String && item.isNotEmpty) {
      return {
        'name': item,
        'locale': 'en-US',
        'gender': '',
        'identifier': item,
        'quality': '',
      };
    }
    return null;
  }

  Future<void> _discoverAndSelectVoices() async {
    if (!kIsWeb && Platform.isLinux) {
      final linuxVoices = _linuxSpeechEngine.getAvailableVoices();
      availableVoices.assignAll(linuxVoices);
      _bestMaleVoice =
          findBestVoiceForGender(CoachVoiceGender.male, linuxVoices);
      _bestFemaleVoice =
          findBestVoiceForGender(CoachVoiceGender.female, linuxVoices);
    } else if (!_isTestEnv) {
      try {
        final rawVoices = await _flutterTts.getVoices;
        if (rawVoices is List) {
          final parsed = rawVoices
              .map(_parseVoiceItem)
              .whereType<Map<String, String>>()
              .toList();
          if (parsed.isNotEmpty) {
            availableVoices.assignAll(parsed);
            _bestMaleVoice =
                findBestVoiceForGender(CoachVoiceGender.male, parsed);
            _bestFemaleVoice =
                findBestVoiceForGender(CoachVoiceGender.female, parsed);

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
        debugPrint('[TtsService] Voice detection note: $e');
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

  /// Evaluates and selects the most realistic, natural, and clear human voice
  /// available on Windows, macOS, or Linux for the specified [gender].
  Map<String, String>? findBestVoiceForGender(
    CoachVoiceGender gender,
    List<Map<String, String>> voices,
  ) {
    if (voices.isEmpty) return null;

    final isTargetMale = gender == CoachVoiceGender.male;
    Map<String, String>? bestMatch;
    int highestScore = -999999;

    for (final voice in voices) {
      final matchesGender = _isVoiceOfGender(voice, isMale: isTargetMale);
      if (_isVoiceOfGender(voice, isMale: !isTargetMale) && !matchesGender) {
        continue;
      }

      final name = (voice['name'] ?? '').toLowerCase();
      final locale = (voice['locale'] ?? '').toLowerCase();
      final identifier = (voice['identifier'] ?? '').toLowerCase();
      final quality = (voice['quality'] ?? '').toLowerCase();

      bool hasTag(String t) =>
          name.contains(t) || identifier.contains(t) || quality.contains(t);

      int score = matchesGender ? 150 : 20;

      // Locale matching
      if (locale == 'en-us' || locale.startsWith('en_us')) {
        score += 100;
      } else if (locale == 'en-gb' || locale.startsWith('en_gb')) {
        score += 80;
      } else if (locale.startsWith('en')) {
        score += 70;
      } else {
        score += locale.isEmpty ? 10 : -250;
      }

      // Tier 1: Natural / Neural AI voices (Windows 11 Natural, Edge Neural, Wavenet)
      if (hasTag('natural')) score += 500;
      if (hasTag('neural')) score += 500;
      if (hasTag('online')) score += 200;
      if (hasTag('wavenet') || hasTag('neural2')) score += 400;

      // Tier 2: macOS Premium & Enhanced voices / High-quality modern synthesizers
      if (hasTag('premium')) score += 350;
      if (hasTag('enhanced')) score += 250;
      if (hasTag('high') || hasTag('hq')) score += 150;

      // Apple's flagship Alex voice (breathes and pauses naturally)
      if (isTargetMale && (name == 'alex' || identifier.contains('.alex'))) {
        score += 320;
      }

      // Specific natural persona recognition with quality weighting
      if (isTargetMale) {
        if (hasTag('guy') ||
            hasTag('christopher') ||
            hasTag('ryan') ||
            hasTag('eric') ||
            hasTag('evan') ||
            hasTag('nathan') ||
            hasTag('steffan')) {
          score += 260;
        } else if (hasTag('mark') ||
            hasTag('tom') ||
            hasTag('daniel') ||
            hasTag('oliver') ||
            hasTag('brian')) {
          score += 180;
        } else if (hasTag('david') || hasTag('george')) {
          score += 60;
        }
      } else {
        if (hasTag('jenny') ||
            hasTag('aria') ||
            hasTag('ava') ||
            hasTag('zoe') ||
            hasTag('sophia') ||
            hasTag('emma') ||
            hasTag('sonia')) {
          score += 260;
        } else if (hasTag('samantha') ||
            hasTag('allison') ||
            hasTag('libby') ||
            hasTag('victoria') ||
            hasTag('karen')) {
          score += 180;
        } else if (hasTag('zira') || hasTag('susan') || hasTag('hazel')) {
          score += 60;
        }
      }

      // Penalties for low-quality, robotic, or novelty voices
      if (hasTag('compact') || hasTag('sample') || hasTag('preview')) {
        score -= 200;
      }
      if (name.contains('espeak') && !hasTag('ng')) {
        score -= 150;
      }

      // Novelty and robotic voices on macOS/Linux to strictly avoid
      if (hasTag('bad news') ||
          hasTag('bells') ||
          hasTag('boing') ||
          hasTag('bubbles') ||
          hasTag('cellos') ||
          hasTag('deranged') ||
          hasTag('good news') ||
          hasTag('hysterical') ||
          hasTag('pipe organ') ||
          hasTag('trinoids') ||
          hasTag('whisper') ||
          hasTag('zarvox') ||
          hasTag('albert') ||
          (isTargetMale && name == 'fred')) {
        score -= 600;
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

  /// Resolves the optimal natural acoustic pitch for [voice] and [gender].
  ///
  /// Neural, natural, and enhanced voices are captured at authentic human pitch;
  /// digital pitch shifting degrades vocal tract formants and causes robotic artifacts.
  double _resolveNaturalPitch(
      Map<String, String>? voice, CoachVoiceGender gender) {
    final name = (voice?['name'] ?? '').toLowerCase();
    final identifier = (voice?['identifier'] ?? '').toLowerCase();
    final isNatural = name.contains('natural') ||
        name.contains('neural') ||
        name.contains('premium') ||
        name.contains('enhanced') ||
        identifier.contains('natural') ||
        identifier.contains('neural') ||
        name == 'alex' ||
        identifier.contains('.alex');

    if (isNatural) {
      // Natural recorded human voices sound best at 1.0 (zero digital formant warping)
      return 1.0;
    }

    // Standard desktop voices: subtle tuning without robotic distortion
    return gender == CoachVoiceGender.female ? 1.01 : 0.99;
  }

  /// Maps user speed setting to natural conversational cadence (145-155 WPM).
  double _resolveSpeechRate(double speed) {
    return (speed * 0.49).clamp(0.1, 1.0);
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
    final int currentGen = ++_speechGeneration;

    final item = _QueuedUtterance(
      text: cleanText,
      utteranceId: utteranceId,
      gender: gender ?? selectedVoiceGender.value,
      volume: isMuted.value ? 0.0 : (volume ?? voiceVolume.value),
      speed: speed ?? speechSpeed.value,
    );

    _isQueueBusy = true;
    currentlySpeakingId.value = utteranceId;
    isPlaying.value = true;
    isPaused.value = false;

    await _speakItem(item, currentGen);
  }

  /// Enqueues a streamed sentence for sequential TTS playback without
  /// interrupting sentences currently being spoken.
  Future<void> enqueueSentence(
    String text, {
    String? utteranceId,
    CoachVoiceGender? gender,
    double? volume,
    double? speed,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;

    final item = _QueuedUtterance(
      text: cleanText,
      utteranceId: utteranceId,
      gender: gender ?? selectedVoiceGender.value,
      volume: isMuted.value ? 0.0 : (volume ?? voiceVolume.value),
      speed: speed ?? speechSpeed.value,
    );

    if (_isQueueBusy || isPlaying.value) {
      if (utteranceId != null) {
        currentlySpeakingId.value ??= utteranceId;
      }
      _speechQueue.add(item);
      return;
    }

    final int currentGen = ++_speechGeneration;
    _isQueueBusy = true;
    currentlySpeakingId.value = utteranceId;
    isPlaying.value = true;
    isPaused.value = false;

    await _speakItem(item, currentGen);
  }

  Future<void> _speakItem(_QueuedUtterance item, int currentGen) async {
    if (currentGen != _speechGeneration) return;

    if (item.utteranceId != null) {
      currentlySpeakingId.value = item.utteranceId;
    }

    if (_isTestEnv) {
      _startMockFallback(item.text, item.speed, currentGen);
      return;
    }

    // Preprocess text for clear, articulate, and natural human-like pronunciation
    final speechText = TtsSpeechPreprocessor.prepareForSpeech(item.text);
    if (speechText.isEmpty) {
      if (currentGen == _speechGeneration) {
        _handleUtteranceCompleted();
      }
      return;
    }

    if (currentGen != _speechGeneration) return;

    // Native Linux Desktop TTS handling
    if (!kIsWeb && Platform.isLinux) {
      try {
        if (currentGen != _speechGeneration) return;
        await _linuxSpeechEngine.speak(
          speechText,
          gender: item.gender,
          volume: item.volume,
          speed: item.speed,
          onStart: () {
            if (currentGen == _speechGeneration) {
              isPlaying.value = true;
              isPaused.value = false;
            }
          },
          onComplete: () {
            if (currentGen == _speechGeneration) {
              _handleUtteranceCompleted();
            }
          },
        );
        return;
      } catch (e) {
        debugPrint('[TtsService] Linux speech engine note: $e');
      }
    }

    try {
      final rate = _resolveSpeechRate(item.speed);
      if (currentGen != _speechGeneration) return;
      await _flutterTts.setSpeechRate(rate);

      if (currentGen != _speechGeneration) return;
      await _flutterTts.setVolume(item.volume.clamp(0.0, 1.0));

      final voice = item.gender == CoachVoiceGender.male
          ? _bestMaleVoice
          : _bestFemaleVoice;
      final targetLocale = voice?['locale'] ?? 'en-US';

      try {
        if (currentGen != _speechGeneration) return;
        await _flutterTts.setLanguage(targetLocale);
      } catch (e) {
        debugPrint('[TtsService] setLanguage note: $e');
      }

      final voiceName = voice?['name'];
      if (voiceName != null && voiceName.isNotEmpty) {
        try {
          final voiceMap = <String, String>{
            'name': voiceName,
            'locale': targetLocale,
          };
          final identifier = voice?['identifier'];
          if (identifier != null && identifier.isNotEmpty) {
            voiceMap['identifier'] = identifier;
          }
          if (currentGen != _speechGeneration) return;
          await _flutterTts.setVoice(voiceMap);
        } catch (e) {
          debugPrint('[TtsService] setVoice note: $e');
        }
      }

      final naturalPitch = _resolveNaturalPitch(voice, item.gender);
      if (currentGen != _speechGeneration) return;
      await _flutterTts.setPitch(naturalPitch);

      if (currentGen != _speechGeneration) return;
      await _flutterTts.speak(speechText);
      if (currentGen != _speechGeneration) {
        await _flutterTts.stop();
      }
    } catch (e) {
      debugPrint('[TtsService] speak error (or fallback runtime): $e');
      if (currentGen == _speechGeneration) {
        _startMockFallback(speechText, item.speed, currentGen);
      }
    }
  }

  void _startMockFallback(String text, double speed, [int? generation]) {
    if (kDebugMode || _isTestEnv) {
      _mockFallbackTimer?.cancel();
      final wordCount = text.split(RegExp(r'\s+')).length;
      final durationMs = ((wordCount * 250) / speed).clamp(600, 3500).toInt();
      _mockFallbackTimer = Timer(
        Duration(milliseconds: durationMs),
        () {
          if (generation == null || generation == _speechGeneration) {
            _handleUtteranceCompleted();
          }
        },
      );
    } else {
      _completePlaybackSession();
    }
  }

  Future<void> stop() async {
    _speechGeneration++;
    _speechQueue.clear();
    _isQueueBusy = false;
    _mockFallbackTimer?.cancel();
    _mockFallbackTimer = null;
    if (!kIsWeb && Platform.isLinux) {
      await _linuxSpeechEngine.stop();
    }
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
