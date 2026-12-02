import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:dio/dio.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:whisper_ggml/whisper_ggml.dart';
import '../data/database/app_database.dart';

/// Supported offline Whisper.cpp English models
enum WhisperSttModel {
  baseEn(
    id: 'base.en',
    label: 'Base (base.en)',
    shortLabel: 'Base',
    description: 'Fastest offline English transcription with low memory usage',
    whisperModel: WhisperModel.baseEn,
    fileName: 'ggml-base.en.bin',
    sizeLabel: '~142 MB',
    minValidSizeBytes: 100 * 1024 * 1024,
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin',
  ),
  smallEn(
    id: 'small.en',
    label: 'Small (small.en)',
    shortLabel: 'Small',
    description: 'Higher accuracy offline English transcription for complex speech',
    whisperModel: WhisperModel.smallEn,
    fileName: 'ggml-small.en.bin',
    sizeLabel: '~466 MB',
    minValidSizeBytes: 350 * 1024 * 1024,
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.en.bin',
  );

  final String id;
  final String label;
  final String shortLabel;
  final String description;
  final WhisperModel whisperModel;
  final String fileName;
  final String sizeLabel;
  final int minValidSizeBytes;
  final String downloadUrl;

  const WhisperSttModel({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.description,
    required this.whisperModel,
    required this.fileName,
    required this.sizeLabel,
    required this.minValidSizeBytes,
    required this.downloadUrl,
  });

  static WhisperSttModel fromId(String? id) {
    return WhisperSttModel.values.firstWhere(
      (m) => m.id == id,
      orElse: () => WhisperSttModel.baseEn,
    );
  }
}

typedef _WhisperReqNative = Pointer<Utf8> Function(Pointer<Utf8> body);

Future<Map<String, dynamic>> _callWindowsWhisperNative(
  Map<String, dynamic> payload,
) {
  final bodyJson = jsonEncode(payload);
  return Isolate.run(() {
    final lib = DynamicLibrary.open('whisper_ggml.dll');
    final requestFn =
        lib.lookupFunction<_WhisperReqNative, _WhisperReqNative>('request');
    final bodyPtr = bodyJson.toNativeUtf8();
    try {
      final resPtr = requestFn(bodyPtr);
      final raw = resPtr.toDartString();
      // Do NOT call malloc.free(resPtr) on Windows: package:ffi's malloc.free
      // invokes CoTaskMemFree(), while whisper_ggml.dll allocates with C malloc().
      return jsonDecode(raw) as Map<String, dynamic>;
    } finally {
      malloc.free(bodyPtr);
    }
  });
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
  final Rx<WhisperSttModel> selectedModel = WhisperSttModel.baseEn.obs;
  final RxMap<WhisperSttModel, bool> downloadedModels = <WhisperSttModel, bool>{
    WhisperSttModel.baseEn: false,
    WhisperSttModel.smallEn: false,
  }.obs;
  final Rx<SttState> sttState = SttState.idle.obs;
  final RxBool isModelReady = false.obs;
  final RxBool isLoadingModel = false.obs;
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
  WhisperSttModel? _checkedModel;
  WhisperSttModel? _activeLoadedModel;

  static const String _keySelectedModel = 'whisper_stt_selected_model';
  static const String _dbKeySelectedModel = 'whisper_stt_model';

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<WhisperSttService> init() async {
    _initStorage();
    await _loadSettings();
    await checkModelStatus();
    return this;
  }

  void initSync() {
    _initStorage();
    _loadSettingsSync();
    if (_isTestEnv) {
      final model = selectedModel.value;
      isModelReady.value = false;
      isLoadingModel.value = false;
      statusMessage.value = '${model.label} not downloaded (${model.sizeLabel})';
      return;
    }
    checkModelStatus();
  }

  void _initStorage() {
    if (_isTestEnv) {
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

  void _loadSettingsSync() {
    try {
      final savedId = _storage?.read<String>(_keySelectedModel);
      if (savedId != null) {
        selectedModel.value = WhisperSttModel.fromId(savedId);
      }
    } catch (e) {
      debugPrint('[WhisperSttService] Load sync settings error: $e');
    }
  }

  Future<void> _loadSettings() async {
    _loadSettingsSync();
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final dbModelId = await AppDatabase.instance.appSettingsDao
          .getSetting(_dbKeySelectedModel);
      if (dbModelId != null && dbModelId.isNotEmpty) {
        selectedModel.value = WhisperSttModel.fromId(dbModelId);
        _storage?.write(_keySelectedModel, selectedModel.value.id);
      }
    } catch (e) {
      debugPrint('[WhisperSttService] Load DB settings note: $e');
    }
  }

  Future<void> _persistSelectedModel(WhisperSttModel model) async {
    try {
      _storage?.write(_keySelectedModel, model.id);
    } catch (e) {
      debugPrint('[WhisperSttService] Save GetStorage model error: $e');
    }
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.appSettingsDao
          .setSetting(_dbKeySelectedModel, model.id);
    } catch (e) {
      debugPrint('[WhisperSttService] Save DB model note: $e');
    }
  }

  /// Switch between Whisper Base (base.en) and Small (small.en) models.
  Future<bool> selectModel(WhisperSttModel model) async {
    if (sttState.value.isBusy) {
      errorMessage.value =
          'Cannot switch Whisper model while recording or transcribing.';
      return false;
    }

    if (isDownloadingModel.value) {
      cancelDownload();
    }

    final changed = selectedModel.value != model;
    selectedModel.value = model;
    errorMessage.value = null;
    await _persistSelectedModel(model);

    if (changed && _activeLoadedModel != null && _activeLoadedModel != model) {
      await _releaseNativeModel();
      _activeLoadedModel = null;
    }

    return await checkModelStatus();
  }

  Future<void> _releaseNativeModel() async {
    try {
      if (!kIsWeb && Platform.isWindows) {
        await _callWindowsWhisperNative({'@type': 'releaseModel'});
      } else {
        await _whisperControllerInstance?.releaseModel();
      }
    } catch (e) {
      debugPrint('[WhisperSttService] releaseModel note: $e');
    }
  }

  /// Returns the target local path for the given (or currently selected) model file.
  Future<String> getModelPath([WhisperSttModel? model]) async {
    final target = model ?? selectedModel.value;
    try {
      if (_isTestEnv) {
        return '${Directory.systemTemp.path}/${target.fileName}';
      }
      return await _whisperController.getPath(target.whisperModel);
    } catch (_) {
      try {
        final dir = await getApplicationSupportDirectory();
        return '${dir.path}/${target.fileName}';
      } catch (_) {
        return '${Directory.systemTemp.path}/${target.fileName}';
      }
    }
  }

  /// Checks whether a specific model is already downloaded locally and valid.
  Future<bool> isModelDownloaded(WhisperSttModel model) async {
    try {
      final path = await getModelPath(model);
      final file = File(path);
      return await file.exists() &&
          await file.length() >= model.minValidSizeBytes;
    } catch (_) {
      return false;
    }
  }

  Future<void> _refreshAllDownloadedModels() async {
    for (final m in WhisperSttModel.values) {
      downloadedModels[m] = await isModelDownloaded(m);
    }
  }

  /// Checks whether the currently selected model is downloaded and ready locally.
  /// Searches standard whisper_ggml storage, assets/stt_modal/, documents, and
  /// application support directories.
  Future<bool> checkModelStatus() async {
    if (_isTestEnv) {
      final targetModel = selectedModel.value;
      for (final m in WhisperSttModel.values) {
        final f = File('${Directory.systemTemp.path}/${m.fileName}');
        downloadedModels[m] =
            f.existsSync() && f.lengthSync() >= m.minValidSizeBytes;
      }
      final ready = downloadedModels[targetModel] ?? false;
      isModelReady.value = ready;
      isLoadingModel.value = false;
      statusMessage.value = ready
          ? '${targetModel.label} ready (Offline)'
          : '${targetModel.label} not downloaded (${targetModel.sizeLabel})';
      errorMessage.value = null;
      return ready;
    }
    if (_modelCheckCompleter != null) {
      final prevResult = await _modelCheckCompleter!.future;
      if (_checkedModel == selectedModel.value) {
        return prevResult;
      }
    }
    final targetModel = selectedModel.value;
    _checkedModel = targetModel;
    final completer = Completer<bool>();
    _modelCheckCompleter = completer;
    isLoadingModel.value = true;
    statusMessage.value = 'Checking ${targetModel.label}...';

    try {
      final result = await _performCheckModelStatus(targetModel);
      await _refreshAllDownloadedModels();
      completer.complete(result);
      return result;
    } catch (e) {
      debugPrint('[WhisperSttService] checkModelStatus exception: $e');
      isModelReady.value = false;
      statusMessage.value = 'Error checking ${targetModel.label}';
      completer.complete(false);
      return false;
    } finally {
      isLoadingModel.value = false;
      _modelCheckCompleter = null;
    }
  }

  Future<bool> _performCheckModelStatus(WhisperSttModel model) async {
    try {
      final path = await getModelPath(model);
      final targetFile = File(path);

      if (await targetFile.exists()) {
        final length = await targetFile.length();
        if (length >= model.minValidSizeBytes) {
          isModelReady.value = true;
          statusMessage.value = '${model.label} ready (Offline)';
          errorMessage.value = null;
          return true;
        } else {
          // Incomplete or corrupted file: clean it up safely
          try {
            await targetFile.delete();
          } catch (_) {}
          isModelReady.value = false;
          statusMessage.value = '${model.label} file incomplete';
        }
      }

      final candidatePaths = await _collectCandidatePaths(model.fileName);

      for (final candidate in candidatePaths) {
        final candidateFile = File(candidate);
        if (await candidateFile.exists()) {
          final length = await candidateFile.length();
          if (length >= model.minValidSizeBytes) {
            debugPrint(
              '[WhisperSttService] Found ${model.id} at $candidate ($length bytes)',
            );
            if (candidateFile.absolute.path.toLowerCase() !=
                targetFile.absolute.path.toLowerCase()) {
              statusMessage.value = 'Loading local ${model.label}...';
              await targetFile.parent.create(recursive: true);
              final tempFile = File('$path.tmp');
              if (await tempFile.exists()) {
                await tempFile.delete();
              }
              await candidateFile.openRead().pipe(tempFile.openWrite());
              if (await tempFile.exists() &&
                  await tempFile.length() >= model.minValidSizeBytes) {
                if (await targetFile.exists()) {
                  await targetFile.delete();
                }
                await tempFile.rename(path);
              } else {
                continue;
              }
            }
            isModelReady.value = true;
            statusMessage.value = '${model.label} ready (Offline)';
            errorMessage.value = null;
            return true;
          }
        }
      }

      // Check Flutter rootBundle asset package if bundled
      try {
        final byteData =
            await rootBundle.load('assets/stt_modal/${model.fileName}');
        if (byteData.lengthInBytes >= model.minValidSizeBytes) {
          statusMessage.value = 'Extracting ${model.label}...';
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
              await tempFile.length() >= model.minValidSizeBytes) {
            if (await targetFile.exists()) {
              await targetFile.delete();
            }
            await tempFile.rename(path);
            isModelReady.value = true;
            statusMessage.value = '${model.label} ready (Offline)';
            errorMessage.value = null;
            return true;
          }
        }
      } catch (_) {
        // Asset not packaged
      }

      isModelReady.value = false;
      statusMessage.value = '${model.label} not downloaded (${model.sizeLabel})';
      return false;
    } catch (e) {
      debugPrint('[WhisperSttService] _performCheckModelStatus error: $e');
      isModelReady.value = false;
      statusMessage.value = 'Error checking ${model.label}';
      return false;
    }
  }

  Future<List<String>> _collectCandidatePaths(String fileName) async {
    final candidatePaths = <String>[
      'assets/stt_modal/$fileName',
      'stt_modal/$fileName',
      '${Directory.current.path}/assets/stt_modal/$fileName',
      '${Directory.current.path}/stt_modal/$fileName',
    ];

    var searchDir = Directory.current;
    for (int i = 0; i < 6; i++) {
      candidatePaths.add('${searchDir.path}/assets/stt_modal/$fileName');
      final parent = searchDir.parent;
      if (parent.path == searchDir.path) break;
      searchDir = parent;
    }

    if (!kIsWeb) {
      try {
        var exeDir = File(Platform.resolvedExecutable).parent;
        for (int i = 0; i < 7; i++) {
          candidatePaths.add('${exeDir.path}/assets/stt_modal/$fileName');
          candidatePaths.add(
            '${exeDir.path}/data/flutter_assets/assets/stt_modal/$fileName',
          );
          final parent = exeDir.parent;
          if (parent.path == exeDir.path) break;
          exeDir = parent;
        }
      } catch (_) {}
    }

    try {
      final docDir = await getApplicationDocumentsDirectory();
      candidatePaths.add('${docDir.path}/$fileName');
      candidatePaths.add('${docDir.path}/assets/stt_modal/$fileName');
    } catch (_) {}

    try {
      final supportDir = await getApplicationSupportDirectory();
      candidatePaths.add('${supportDir.path}/assets/stt_modal/$fileName');
      candidatePaths.add('${supportDir.path}/$fileName');
    } catch (_) {}

    return candidatePaths;
  }

  /// Downloads the selected (or specified) Whisper model locally with progress.
  Future<bool> downloadModel([WhisperSttModel? model]) async {
    if (isDownloadingModel.value) return false;

    final target = model ?? selectedModel.value;
    if (selectedModel.value != target) {
      selectedModel.value = target;
      await _persistSelectedModel(target);
    }

    isDownloadingModel.value = true;
    downloadProgress.value = 0.0;
    errorMessage.value = null;
    statusMessage.value =
        'Connecting to download ${target.label} (${target.sizeLabel})...';

    _downloadCancelToken = CancelToken();

    try {
      final destinationPath = await getModelPath(target);
      final tempDownloadPath = '$destinationPath.tmp';

      final file = File(tempDownloadPath);
      await file.parent.create(recursive: true);
      if (await file.exists()) {
        await file.delete();
      }

      statusMessage.value = 'Downloading ${target.label}...';

      await _dio.download(
        target.downloadUrl,
        tempDownloadPath,
        cancelToken: _downloadCancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final progress = received / total;
            downloadProgress.value = progress;
            final mbReceived = (received / (1024 * 1024)).toStringAsFixed(1);
            final mbTotal = (total / (1024 * 1024)).toStringAsFixed(1);
            statusMessage.value =
                'Downloading ${target.shortLabel}: $mbReceived / $mbTotal MB (${(progress * 100).toInt()}%)';
          }
        },
      );

      final downloadedFile = File(tempDownloadPath);
      if (await downloadedFile.exists() &&
          await downloadedFile.length() >= target.minValidSizeBytes) {
        final targetFile = File(destinationPath);
        if (await targetFile.exists()) {
          await targetFile.delete();
        }
        await downloadedFile.rename(destinationPath);

        isModelReady.value = true;
        statusMessage.value = '${target.label} downloaded & ready (Offline)';
        downloadProgress.value = 1.0;
        return true;
      } else {
        throw Exception('Downloaded model file is incomplete or corrupted.');
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        statusMessage.value = 'Download cancelled';
      } else {
        errorMessage.value = 'Download failed: ${e.message}';
        statusMessage.value = 'Download failed';
      }
      return false;
    } catch (e) {
      errorMessage.value = 'Error downloading ${target.label}: $e';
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

  /// Deletes a downloaded Whisper model file from local storage.
  Future<bool> deleteModel([WhisperSttModel? model]) async {
    final target = model ?? selectedModel.value;

    if (sttState.value.isBusy) {
      errorMessage.value =
          'Cannot delete Whisper model while recording or transcribing.';
      return false;
    }
    if (isDownloadingModel.value) {
      cancelDownload();
    }

    if (_activeLoadedModel == target) {
      await _releaseNativeModel();
      _activeLoadedModel = null;
    }

    try {
      if (_isTestEnv) {
        final path = '${Directory.systemTemp.path}/${target.fileName}';
        final file = File(path);
        if (file.existsSync()) {
          file.deleteSync();
        }
        final tmpFile = File('$path.tmp');
        if (tmpFile.existsSync()) {
          tmpFile.deleteSync();
        }
      } else {
        final path = await getModelPath(target);
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
        final tmpFile = File('$path.tmp');
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
      }

      downloadedModels[target] = false;
      errorMessage.value = null;

      if (target == selectedModel.value) {
        isModelReady.value = false;
        statusMessage.value =
            '${target.label} deleted — not downloaded (${target.sizeLabel})';
      }
      return true;
    } catch (e) {
      debugPrint('[WhisperSttService] deleteModel error: $e');
      errorMessage.value = 'Failed to delete ${target.label}: $e';
      return false;
    }
  }

  /// Request and verify microphone permissions.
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
            'Microphone access is permanently denied. Please enable it in system settings.';
        return false;
      } else {
        errorMessage.value = 'Microphone permission denied.';
        return false;
      }
    } catch (e) {
      debugPrint('[WhisperSttService] Permission check error: $e');
      try {
        return await _audioRecorder.hasPermission();
      } catch (_) {
        errorMessage.value = 'Could not verify microphone permission.';
        return false;
      }
    }
  }

  /// Start recording voice input (16 kHz mono WAV).
  Future<bool> startRecording() async {
    if (sttState.value.isBusy) {
      errorMessage.value = sttState.value.isTranscribing
          ? 'Please wait, transcription is still in progress.'
          : 'Microphone is already recording.';
      return false;
    }

    final model = selectedModel.value;
    if (!isModelReady.value) {
      final ready = await checkModelStatus();
      if (!ready) {
        errorMessage.value =
            '${model.label} model is not downloaded. Please download it in Settings or the prompt.';
        sttState.value = SttState.error;
        return false;
      }
    }

    final hasPerm = await checkMicrophonePermission();
    if (!hasPerm) {
      sttState.value = SttState.error;
      return false;
    }

    try {
      if (await _audioRecorder.isRecording()) {
        await _audioRecorder.stop();
      }

      final tempDir = await getTemporaryDirectory();
      await tempDir.create(recursive: true);
      _currentRecordingPath = p.join(
        tempDir.path,
        'whisper_record_${DateTime.now().millisecondsSinceEpoch}.wav',
      );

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
      statusMessage.value = 'Recording (${model.shortLabel})...';

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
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

  /// Stop recording and transcribe offline using the selected Whisper model.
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
    final model = selectedModel.value;
    sttState.value = SttState.transcribing;
    statusMessage.value = 'Transcribing offline with ${model.label}...';

    if (audioPath == null || !File(audioPath).existsSync()) {
      errorMessage.value = 'No audio recorded.';
      sttState.value = SttState.error;
      _cleanupCurrentRecording();
      return null;
    }

    final recordedFile = File(audioPath);
    if (await recordedFile.length() < 1024) {
      errorMessage.value = 'Audio clip was too short.';
      sttState.value = SttState.idle;
      statusMessage.value = '${model.label} ready (Offline)';
      _cleanupCurrentRecording();
      return null;
    }

    try {
      if (_activeLoadedModel != null && _activeLoadedModel != model) {
        await _releaseNativeModel();
      }
      _activeLoadedModel = model;

      String transcription;
      if (!kIsWeb && Platform.isWindows) {
        final modelPath = await getModelPath(model);
        final response = await _callWindowsWhisperNative({
          '@type': 'getTextFromWavFile',
          'audio': audioPath,
          'model': modelPath,
          'is_translate': false,
          'threads': 4,
          'is_verbose': false,
          'language': 'en',
          'is_special_tokens': false,
          'is_no_timestamps': true,
          'n_processors': 1,
          'split_on_word': false,
          'no_fallback': false,
          'is_realtime': false,
          'diarize': false,
          'speed_up': false,
          'initial_prompt':
              'Hello, technical interview and English conversation practice. Please transcribe clearly in English.',
          'no_context': false,
          'suppress_non_speech_tokens': true,
          'keep_model_loaded': true,
        });
        if (response['text'] == null && response['message'] != null) {
          throw Exception(response['message']);
        }
        transcription = (response['text'] as String? ?? '').trim();
      } else {
        final result = await _whisperController.transcribe(
          model: model.whisperModel,
          audioPath: audioPath,
          lang: 'en',
          initialPrompt:
              'Hello, technical interview and English conversation practice. Please transcribe clearly in English.',
          keepModelLoaded: true,
          suppressNonSpeechTokens: true,
          splitOnWord: false,
        );
        transcription = result?.transcription.text.trim() ?? '';
      }

      _cleanupCurrentRecording();

      if (transcription.isNotEmpty) {
        lastTranscribedText.value = transcription;
        sttState.value = SttState.success;
        errorMessage.value = null;
        statusMessage.value = '${model.label} ready (Offline)';
        return transcription;
      } else {
        sttState.value = SttState.idle;
        statusMessage.value = 'No speech detected (${model.shortLabel})';
        return null;
      }
    } catch (e) {
      debugPrint('[WhisperSttService] Transcription error: $e');
      errorMessage.value = 'Offline transcription error: $e';
      sttState.value = SttState.error;
      statusMessage.value = '${model.label} transcription error';
      _cleanupCurrentRecording();
      return null;
    }
  }

  /// Cancel current recording without transcribing.
  Future<void> cancelRecording() async {
    _recordingTimer?.cancel();
    try {
      await _audioRecorder.stop();
    } catch (_) {}
    _cleanupCurrentRecording();
    sttState.value = SttState.idle;
    recordingDuration.value = Duration.zero;
    statusMessage.value = isModelReady.value
        ? '${selectedModel.value.label} ready (Offline)'
        : '${selectedModel.value.label} not downloaded';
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
    if (_isTestEnv) {
      super.onClose();
      return;
    }
    try {
      _audioRecorderInstance?.dispose();
    } catch (_) {}
    try {
      if (!kIsWeb && Platform.isWindows) {
        unawaited(_releaseNativeModel());
      } else {
        _whisperControllerInstance?.releaseModel();
      }
    } catch (_) {}
    super.onClose();
  }
}
