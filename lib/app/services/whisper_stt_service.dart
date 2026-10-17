import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

/// Supported languages for offline Whisper Base STT
enum WhisperLanguage {
  auto('auto', 'Auto Detect', 'auto'),
  english('en', 'English', 'en-IN'),
  hindi('hi', 'हिंदी (Hindi)', 'hi-IN'),
  gujarati('gu', 'ગુજરાતી (Gujarati)', 'gu-IN');

  final String code;
  final String label;
  final String locale;

  const WhisperLanguage(this.code, this.label, this.locale);

  bool get isAuto => this == WhisperLanguage.auto;

  static WhisperLanguage fromCode(String code) {
    return WhisperLanguage.values.firstWhere(
      (lang) => lang.code == code,
      orElse: () => WhisperLanguage.auto,
    );
  }
}

/// Transcription and recording state
enum SttState {
  idle,
  recording,
  transcribing,
  success,
  error;

  bool get isRecording => this == SttState.recording;
  bool get isTranscribing => this == SttState.transcribing;
  bool get isBusy => isRecording || isTranscribing;
}

class WhisperSttService extends GetxService {
  static WhisperSttService get to => Get.find<WhisperSttService>();

  WhisperController? _whisperControllerInstance;
  AudioRecorder? _audioRecorderInstance;

  WhisperController get _whisperController =>
      _whisperControllerInstance ??= WhisperController();

  AudioRecorder get _audioRecorder =>
      _audioRecorderInstance ??= AudioRecorder();
  final Dio _dio = Dio();
  GetStorage? _storage;

  // --- Observables ---
  final Rx<WhisperLanguage> selectedLanguage = WhisperLanguage.auto.obs;
  final Rx<WhisperLanguage> detectedLanguage = WhisperLanguage.english.obs;
  final Rx<SttState> sttState = SttState.idle.obs;
  final RxBool isModelReady = false.obs;
  final RxBool isDownloadingModel = false.obs;
  final RxDouble downloadProgress = 0.0.obs; // 0.0 to 1.0
  final RxString statusMessage = ''.obs;
  final RxnString errorMessage = RxnString();
  final RxString lastTranscribedText = ''.obs;
  final Rx<Duration> recordingDuration = Duration.zero.obs;

  // Local file tracking
  String? _currentRecordingPath;
  Timer? _recordingTimer;
  CancelToken? _downloadCancelToken;
  Completer<bool>? _modelCheckCompleter;

  // Expected model: ggml-base.bin (~141MB - 148MB)
  static const WhisperModel targetModel = WhisperModel.base;
  static const String modelFileName = 'ggml-base.bin';
  static const int minValidModelSizeBytes = 100 * 1024 * 1024; // 100 MB minimum

  // HuggingFace official whisper.cpp base model URL
  static const String modelDownloadUrl =
      'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin';

  static const String _keySttLanguage = 'whisper_stt_selected_language';

  Future<WhisperSttService> init() async {
    _initStorage();
    _loadSettings();
    await checkModelStatus();
    return this;
  }

  void initSync() {
    _initStorage();
    _loadSettings();
    checkModelStatus();
  }

  void _initStorage() {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      _storage = null;
      return;
    }
    try {
      _storage = GetStorage();
    } catch (e) {
      debugPrint('[WhisperSttService] GetStorage init fallback: $e');
      _storage = null;
    }
  }

  void _loadSettings() {
    try {
      final String? langCode = _storage?.read<String>(_keySttLanguage);
      if (langCode != null) {
        selectedLanguage.value = WhisperLanguage.fromCode(langCode);
      }
    } catch (e) {
      debugPrint('[WhisperSttService] Load settings error: $e');
    }
  }

  void setLanguage(WhisperLanguage language) {
    selectedLanguage.value = language;
    try {
      _storage?.write(_keySttLanguage, language.code);
    } catch (e) {
      debugPrint('[WhisperSttService] Save language error: $e');
    }
  }

  /// Returns the target local path for the ggml-base.bin model file
  Future<String> getModelPath() async {
    try {
      if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
        return '${Directory.systemTemp.path}/$modelFileName';
      }
      return await _whisperController.getPath(targetModel);
    } catch (_) {
      try {
        final dir = await getApplicationSupportDirectory();
        return '${dir.path}/$modelFileName';
      } catch (_) {
        return '${Directory.systemTemp.path}/$modelFileName';
      }
    }
  }

  /// Checks whether ggml-base.bin is downloaded and valid locally.
  /// Automatically searches `assets/stt_modal/ggml-base.bin`, application support,
  /// documents, and Flutter root assets. If found in any local path, it prepares
  /// the model for offline inference without requiring external downloads.
  ///
  /// Uses a mutex-guarded Completer to serialize simultaneous initialization requests.
  Future<bool> checkModelStatus() async {
    if (_modelCheckCompleter != null) {
      return _modelCheckCompleter!.future;
    }
    final completer = Completer<bool>();
    _modelCheckCompleter = completer;
    try {
      final result = await _performCheckModelStatus();
      completer.complete(result);
      return result;
    } catch (e) {
      debugPrint('[WhisperSttService] checkModelStatus exception: $e');
      isModelReady.value = false;
      statusMessage.value = 'Error checking model';
      completer.complete(false);
      return false;
    } finally {
      _modelCheckCompleter = null;
    }
  }

  Future<bool> _performCheckModelStatus() async {
    try {
      final path = await getModelPath();
      final targetFile = File(path);

      if (await targetFile.exists()) {
        final length = await targetFile.length();
        if (length >= minValidModelSizeBytes) {
          isModelReady.value = true;
          statusMessage.value = 'Model ready (Offline)';
          errorMessage.value = null;
          return true;
        } else {
          // Incomplete or corrupted file: clean it up safely
          try {
            await targetFile.delete();
          } catch (_) {}
          isModelReady.value = false;
          statusMessage.value = 'Model file corrupted or incomplete';
        }
      }

      // Check fallback locations where user or project placed the model
      // (e.g. assets/stt_modal/ggml-base.bin)
      final candidatePaths = <String>[
        'assets/stt_modal/$modelFileName',
        'stt_modal/$modelFileName',
        '${Directory.current.path}/assets/stt_modal/$modelFileName',
        '${Directory.current.path}/stt_modal/$modelFileName',
      ];

      // Scan up from current working directory
      var searchDir = Directory.current;
      for (int i = 0; i < 6; i++) {
        candidatePaths.add('${searchDir.path}/assets/stt_modal/$modelFileName');
        final parent = searchDir.parent;
        if (parent.path == searchDir.path) break;
        searchDir = parent;
      }

      // Scan up from executable location (Windows/macOS/Linux)
      if (!kIsWeb) {
        try {
          var exeDir = File(Platform.resolvedExecutable).parent;
          for (int i = 0; i < 7; i++) {
            candidatePaths.add(
              '${exeDir.path}/assets/stt_modal/$modelFileName',
            );
            candidatePaths.add(
              '${exeDir.path}/data/flutter_assets/assets/stt_modal/$modelFileName',
            );
            final parent = exeDir.parent;
            if (parent.path == exeDir.path) break;
            exeDir = parent;
          }
        } catch (_) {}
      }

      // Check standard application documents directory
      try {
        final docDir = await getApplicationDocumentsDirectory();
        candidatePaths.add('${docDir.path}/$modelFileName');
        candidatePaths.add('${docDir.path}/assets/stt_modal/$modelFileName');
      } catch (_) {}

      // Check standard application support directory
      try {
        final supportDir = await getApplicationSupportDirectory();
        candidatePaths.add(
          '${supportDir.path}/assets/stt_modal/$modelFileName',
        );
        candidatePaths.add('${supportDir.path}/$modelFileName');
      } catch (_) {}

      for (final candidate in candidatePaths) {
        final candidateFile = File(candidate);
        if (await candidateFile.exists()) {
          final length = await candidateFile.length();
          if (length >= minValidModelSizeBytes) {
            debugPrint(
              '[WhisperSttService] Found model at $candidate ($length bytes)',
            );
            if (candidateFile.absolute.path.toLowerCase() !=
                targetFile.absolute.path.toLowerCase()) {
              statusMessage.value = 'Preparing local Whisper Base model...';
              await targetFile.parent.create(recursive: true);
              final tempFile = File('$path.tmp');
              if (await tempFile.exists()) {
                await tempFile.delete();
              }
              // Stream copy with bounded 64KB buffers to avoid high memory spikes
              final readStream = candidateFile.openRead();
              final writeSink = tempFile.openWrite();
              await readStream.pipe(writeSink);
              if (await tempFile.exists() &&
                  await tempFile.length() >= minValidModelSizeBytes) {
                if (await targetFile.exists()) {
                  await targetFile.delete();
                }
                await tempFile.rename(path);
              } else {
                continue;
              }
            }
            isModelReady.value = true;
            statusMessage.value = 'Model ready (Offline)';
            errorMessage.value = null;
            return true;
          }
        }
      }

      // Check Flutter rootBundle asset package
      try {
        final byteData = await rootBundle.load(
          'assets/stt_modal/$modelFileName',
        );
        if (byteData.lengthInBytes >= minValidModelSizeBytes) {
          statusMessage.value = 'Extracting packaged Whisper Base model...';
          await targetFile.parent.create(recursive: true);
          final tempFile = File('$path.tmp');
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
          final sink = tempFile.openWrite();
          const chunkSize = 64 * 1024;
          final totalBytes = byteData.lengthInBytes;
          for (int offset = 0; offset < totalBytes; offset += chunkSize) {
            final end = (offset + chunkSize < totalBytes)
                ? offset + chunkSize
                : totalBytes;
            sink.add(
              byteData.buffer.asUint8List(
                byteData.offsetInBytes + offset,
                end - offset,
              ),
            );
          }
          await sink.flush();
          await sink.close();

          if (await tempFile.exists() &&
              await tempFile.length() >= minValidModelSizeBytes) {
            if (await targetFile.exists()) {
              await targetFile.delete();
            }
            await tempFile.rename(path);
            isModelReady.value = true;
            statusMessage.value = 'Model ready (Offline)';
            errorMessage.value = null;
            return true;
          }
        }
      } catch (_) {
        // Asset not packaged or not found in bundle
      }

      isModelReady.value = false;
      statusMessage.value = 'Model not downloaded';
      return false;
    } catch (e) {
      debugPrint('[WhisperSttService] _performCheckModelStatus error: $e');
      isModelReady.value = false;
      statusMessage.value = 'Error checking model';
      return false;
    }
  }

  /// Downloads the Whisper Base model locally with real-time progress
  Future<bool> downloadModel() async {
    if (isDownloadingModel.value) return false;

    isDownloadingModel.value = true;
    downloadProgress.value = 0.0;
    errorMessage.value = null;
    statusMessage.value = 'Connecting to download Whisper Base (~142 MB)...';

    _downloadCancelToken = CancelToken();

    try {
      final destinationPath = await getModelPath();
      final tempDownloadPath = '$destinationPath.tmp';

      final file = File(tempDownloadPath);
      await file.parent.create(recursive: true);
      if (await file.exists()) {
        await file.delete();
      }

      statusMessage.value = 'Downloading Whisper Base model...';

      await _dio.download(
        modelDownloadUrl,
        tempDownloadPath,
        cancelToken: _downloadCancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final progress = received / total;
            downloadProgress.value = progress;
            final mbReceived = (received / (1024 * 1024)).toStringAsFixed(1);
            final mbTotal = (total / (1024 * 1024)).toStringAsFixed(1);
            statusMessage.value =
                'Downloading: $mbReceived / $mbTotal MB (${(progress * 100).toInt()}%)';
          }
        },
      );

      final downloadedFile = File(tempDownloadPath);
      if (await downloadedFile.exists() &&
          await downloadedFile.length() >= minValidModelSizeBytes) {
        // Move temp file to final destination
        final targetFile = File(destinationPath);
        if (await targetFile.exists()) {
          await targetFile.delete();
        }
        await downloadedFile.rename(destinationPath);

        isModelReady.value = true;
        statusMessage.value = 'Model downloaded & verified successfully!';
        downloadProgress.value = 1.0;
        return true;
      } else {
        throw Exception('Downloaded file is incomplete or corrupted.');
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        statusMessage.value = 'Download cancelled.';
      } else {
        errorMessage.value = 'Download failed: ${e.message}';
        statusMessage.value = 'Download failed';
      }
      return false;
    } catch (e) {
      errorMessage.value = 'Error downloading model: $e';
      statusMessage.value = 'Download error';
      return false;
    } finally {
      isDownloadingModel.value = false;
      _downloadCancelToken = null;
      await checkModelStatus();
    }
  }

  void cancelDownload() {
    _downloadCancelToken?.cancel('User cancelled download');
    isDownloadingModel.value = false;
    statusMessage.value = 'Download cancelled';
  }

  /// Request and verify microphone permissions
  Future<bool> checkMicrophonePermission() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        return true;
      }

      final status = await Permission.microphone.request();
      if (status.isGranted) {
        return true;
      } else if (status.isPermanentlyDenied) {
        errorMessage.value =
            'Microphone access is permanently denied. Please enable it in device settings.';
        return false;
      } else {
        errorMessage.value = 'Microphone permission denied.';
        return false;
      }
    } catch (e) {
      debugPrint('[WhisperSttService] Permission check error: $e');
      return await _audioRecorder.hasPermission();
    }
  }

  /// Start recording voice input (16 kHz mono WAV)
  Future<bool> startRecording() async {
    if (sttState.value.isBusy) return false;

    // Check model readiness first
    if (!isModelReady.value) {
      final ready = await checkModelStatus();
      if (!ready) {
        errorMessage.value =
            'Whisper Base model is not loaded. Please download or place $modelFileName first.';
        sttState.value = SttState.error;
        return false;
      }
    }

    // Check microphone permission
    final hasPerm = await checkMicrophonePermission();
    if (!hasPerm) {
      sttState.value = SttState.error;
      return false;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      await tempDir.create(recursive: true);
      _currentRecordingPath =
          '${tempDir.path}/whisper_record_${DateTime.now().millisecondsSinceEpoch}.wav';

      // 16 kHz 16-bit mono WAV matches Whisper requirement directly
      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: _currentRecordingPath!,
      );

      sttState.value = SttState.recording;
      errorMessage.value = null;
      recordingDuration.value = Duration.zero;

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        recordingDuration.value += const Duration(seconds: 1);
      });

      return true;
    } catch (e) {
      debugPrint('[WhisperSttService] startRecording error: $e');
      errorMessage.value = 'Failed to start recording: $e';
      sttState.value = SttState.error;
      _cleanupCurrentRecording();
      return false;
    }
  }

  /// Stop recording and transcribe offline with Whisper Base
  Future<String?> stopAndTranscribe() async {
    if (sttState.value != SttState.recording) return null;

    _recordingTimer?.cancel();
    String? audioPath;

    try {
      audioPath = await _audioRecorder.stop();
    } catch (e) {
      debugPrint('[WhisperSttService] Recorder stop error: $e');
    }

    audioPath ??= _currentRecordingPath;
    sttState.value = SttState.transcribing;
    statusMessage.value = 'Transcribing offline via Whisper Base...';

    if (audioPath == null || !File(audioPath).existsSync()) {
      errorMessage.value = 'No audio recorded.';
      sttState.value = SttState.error;
      _cleanupCurrentRecording();
      return null;
    }

    final recordedFile = File(audioPath);
    if (await recordedFile.length() < 1024) {
      // Audio clip is too short or empty
      errorMessage.value = 'Audio clip was too short.';
      sttState.value = SttState.idle;
      _cleanupCurrentRecording();
      return null;
    }

    try {
      final lang = selectedLanguage.value;
      final prompt = _getPromptForLanguage(lang);

      // Perform local offline transcription
      // When auto is selected, pass 'auto' to whisper.cpp to run language identification
      final result = await _whisperController.transcribe(
        model: targetModel,
        audioPath: audioPath,
        lang: lang.isAuto ? 'auto' : lang.code,
        initialPrompt: prompt,
        keepModelLoaded: true,
        suppressNonSpeechTokens: true,
        splitOnWord: false,
      );

      final transcription = result?.transcription.text.trim() ?? '';

      // Clean up temp recording file immediately
      _cleanupCurrentRecording();

      if (transcription.isNotEmpty) {
        lastTranscribedText.value = transcription;
        sttState.value = SttState.success;
        errorMessage.value = null;

        // Automatically detect language among Hindi, English, and Gujarati
        final detected = detectLanguage(transcription);
        detectedLanguage.value = detected;
        statusMessage.value = 'Transcribed (${detected.label})';

        return transcription;
      } else {
        sttState.value = SttState.idle;
        statusMessage.value = 'No speech detected';
        return null;
      }
    } catch (e) {
      debugPrint('[WhisperSttService] Transcription error: $e');
      errorMessage.value = 'Offline transcription error: $e';
      sttState.value = SttState.error;
      _cleanupCurrentRecording();
      return null;
    }
  }

  /// Automatically detect language among Hindi, English, and Gujarati
  /// using native Indic Unicode script analysis and lexical classification.
  WhisperLanguage detectLanguage(String text) {
    if (text.trim().isEmpty) return WhisperLanguage.english;

    int hindiCount = 0; // Devanagari range \u0900 - \u097F
    int gujaratiCount = 0; // Gujarati range \u0A80 - \u0AFF

    for (final rune in text.runes) {
      if (rune >= 0x0900 && rune <= 0x097F) {
        hindiCount++;
      } else if (rune >= 0x0A80 && rune <= 0x0AFF) {
        gujaratiCount++;
      }
    }

    // 1. Distinct native script matching
    if (gujaratiCount > 0 && gujaratiCount >= hindiCount) {
      return WhisperLanguage.gujarati;
    }
    if (hindiCount > 0 && hindiCount > gujaratiCount) {
      return WhisperLanguage.hindi;
    }

    // 2. Lexical keyword detection for Romanized Hindi / Hinglish / Gujarati
    final lower = text.toLowerCase();
    final words = lower.split(RegExp(r'[\s,.;:!?\-\(\)"\x27]+'));

    const gujaratiKeywords = {
      'aane',
      'shu',
      'kahevay',
      'kehvay',
      'kevaay',
      'tene',
      'kem',
      'cho',
      'chhe',
      'che',
      'su',
      'maru',
      'maro',
      'mari',
      'tamaru',
      'tamara',
      'tamari',
      'nathi',
      'nthi',
      'aavjo',
      'aavo',
      'barabar',
      'saras',
      'khabar',
      'aaje',
      'tame',
      'ame',
      'mane',
      'tane',
      'hve',
      'pachhi',
      'bolay',
      'samjao',
      'samjay',
      'bolo',
      'kahe',
      'kaho',
      'kevo',
      'kevi',
      'kevu',
    };

    const hindiKeywords = {
      'isko',
      'usko',
      'kya',
      'bolte',
      'boliye',
      'hain',
      'hai',
      'namaste',
      'mera',
      'meri',
      'mere',
      'naam',
      'aap',
      'aapka',
      'aapki',
      'aapke',
      'hum',
      'hamara',
      'hamari',
      'kyun',
      'kaise',
      'theek',
      'accha',
      'nahi',
      'haan',
      'karta',
      'karti',
      'karenge',
      'karna',
      'tha',
      'thi',
      'the',
      'bhi',
      'bahut',
      'shukriya',
      'dhanyawad',
      'batao',
      'bataiye',
      'samjhao',
      'suno',
      'bolna',
      'bolo',
    };

    int gujaratiMatches = 0;
    int hindiMatches = 0;
    for (final word in words) {
      if (gujaratiKeywords.contains(word)) gujaratiMatches++;
      if (hindiKeywords.contains(word)) hindiMatches++;
    }

    if (gujaratiMatches > hindiMatches && gujaratiMatches > 0) {
      return WhisperLanguage.gujarati;
    }
    if (hindiMatches > gujaratiMatches && hindiMatches > 0) {
      return WhisperLanguage.hindi;
    }

    // Default to English if primary Latin or no Indic script
    return WhisperLanguage.english;
  }

  /// Cancel current recording without transcribing
  Future<void> cancelRecording() async {
    _recordingTimer?.cancel();
    try {
      await _audioRecorder.stop();
    } catch (_) {}
    _cleanupCurrentRecording();
    sttState.value = SttState.idle;
    recordingDuration.value = Duration.zero;
  }

  void _cleanupCurrentRecording() {
    if (_currentRecordingPath != null) {
      try {
        final file = File(_currentRecordingPath!);
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (e) {
        debugPrint('[WhisperSttService] Clean recording file error: $e');
      }
      _currentRecordingPath = null;
    }
  }

  /// Initial prompt tailored for Hindi, English, and Gujarati
  String? _getPromptForLanguage(WhisperLanguage language) {
    switch (language) {
      case WhisperLanguage.auto:
        return 'Hello, technical interview practice. What do you call this? Isko kya bolte hain? Aane shu kahevay? नमस्ते, तकनीकी साक्षात्कार अभ्यास। નમસ્તે, ટેકનિકલ ઇન્ટરવ્યુ વાતચીત પ્રેક્ટિસ.';
      case WhisperLanguage.english:
        return 'Hello, technical interview and conversational practice. What do you call this? Please speak clearly in English.';
      case WhisperLanguage.hindi:
        return 'नमस्ते, तकनीकी साक्षात्कार अभ्यास। Isko kya bolte hain? मुझे यह समझाएं। Hindi and Hinglish conversation.';
      case WhisperLanguage.gujarati:
        return 'નમસ્તે, ટેકનિકલ ઇન્ટરવ્યુ પ્રેક્ટિસ. Aane shu kahevay? મને આ સમજાવો. Gujarati and Gujlish conversation.';
    }
  }

  @override
  void onClose() {
    _recordingTimer?.cancel();
    _downloadCancelToken?.cancel();
    if (sttState.value.isRecording) {
      try {
        _audioRecorderInstance?.stop();
      } catch (_) {}
    }
    _cleanupCurrentRecording();
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      super.onClose();
      return;
    }
    try {
      _audioRecorderInstance?.dispose();
    } catch (_) {}
    try {
      _whisperControllerInstance?.releaseModel();
    } catch (_) {}
    super.onClose();
  }
}
