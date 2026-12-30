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
import '../core/constants/stt_constants.dart';
import '../core/utils/audio_vad_analyzer.dart';
import '../core/utils/transcript_validator.dart';
import '../data/database/app_database.dart';

/// Supported offline Whisper.cpp English models mapped to Low / Medium / High quality.
enum WhisperSttModel {
  tinyEn(
    id: 'tiny.en',
    quality: VoiceRecognitionQuality.low,
    label: 'Tiny (tiny.en)',
    shortLabel: 'Tiny',
    description:
        'Fastest offline English transcription with minimal memory usage',
    whisperModel: WhisperModel.tinyEn,
    fileName: 'ggml-tiny.en.bin',
    sizeLabel: '~75 MB',
    minValidSizeBytes: 50 * 1024 * 1024,
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.en.bin',
  ),
  baseEn(
    id: 'base.en',
    quality: VoiceRecognitionQuality.medium,
    label: 'Base (base.en)',
    shortLabel: 'Base',
    description: 'Balanced speed and accuracy for offline English transcription',
    whisperModel: WhisperModel.baseEn,
    fileName: 'ggml-base.en.bin',
    sizeLabel: '~142 MB',
    minValidSizeBytes: 100 * 1024 * 1024,
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin',
  ),
  smallEn(
    id: 'small.en',
    quality: VoiceRecognitionQuality.high,
    label: 'Small (small.en)',
    shortLabel: 'Small',
    description:
        'Higher accuracy offline English transcription for complex speech',
    whisperModel: WhisperModel.smallEn,
    fileName: 'ggml-small.en.bin',
    sizeLabel: '~466 MB',
    minValidSizeBytes: 350 * 1024 * 1024,
    downloadUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.en.bin',
  );

  final String id;
  final VoiceRecognitionQuality quality;
  final String label;
  final String shortLabel;
  final String description;
  final WhisperModel whisperModel;
  final String fileName;
  final String sizeLabel;
  final int minValidSizeBytes;
  final String downloadUrl;

  String get qualityLabel => quality.label;

  const WhisperSttModel({
    required this.id,
    required this.quality,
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

/// Result of checking microphone access and hardware availability.
enum MicrophoneAvailabilityStatus {
  available,
  disabledOrUnavailable,
  permissionDenied,
}

class WhisperSttService extends GetxService {
  static WhisperSttService get to => Get.find<WhisperSttService>();

  static const MethodChannel _micStatusChannel =
      MethodChannel('com.dutalk/microphone_status');

  /// Checks whether an error thrown while starting capture indicates that the
  /// microphone is muted, disabled, missing, or blocked by permissions.
  static bool isMicrophoneUnavailableError(Object? error) {
    final msg = error?.toString().toLowerCase() ?? '';
    return msg.contains('no_input_device') ||
        msg.contains('no input device') ||
        msg.contains('access is denied') ||
        msg.contains('0x80070005') ||
        msg.contains('0x80070490') ||
        msg.contains('permission denied') ||
        msg.contains('microphone access is disabled');
  }

  WhisperSttService({
    AudioRecorder? customRecorder,
    WhisperController? customWhisperController,
  })  : _audioRecorderInstance = customRecorder,
        _whisperControllerInstance = customWhisperController;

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
    for (final m in WhisperSttModel.values) m: false,
  }.obs;
  final Rx<SttState> sttState = SttState.idle.obs;
  final RxBool isModelReady = false.obs;
  final RxBool isLoadingModel = false.obs;
  final RxBool isDownloadingModel = false.obs;
  final RxDouble downloadProgress = 0.0.obs; // 0.0 to 1.0
  final RxString statusMessage = ''.obs;
  final RxnString errorMessage = RxnString();
  final RxnString lastRejectionReason = RxnString();
  final RxString lastTranscribedText = ''.obs;
  final Rx<Duration> recordingDuration = Duration.zero.obs;

  // Local capture, VAD, and job cancellation state
  String? _currentRecordingPath;
  Timer? _recordingTimer;
  Timer? _silenceMonitorTimer;
  LiveVadRecorderBuffer? _liveVadBuffer;
  StreamSubscription<Uint8List>? _pcmStreamSubscription;
  DateTime? _recordingStartedAt;
  bool _isStreamRecording = false;
  int _recordingGeneration = 0;
  VadAudioMetrics? _lastVadMetrics;
  VadConfig? _vadConfigOverride;
  bool _expectLatinScriptNext = true;

  /// Invoked when the microphone stays active continuously without any speech
  /// for [SttConstants.silenceAutoStopMs] (default 9 seconds).
  VoidCallback? onSilenceAutoStop;

  /// Invoked in Auto Mode once real speech has been detected and followed by
  /// [SttConstants.autoEndOfSpeechSilenceMs] of trailing silence.
  VoidCallback? onSpeechEndDetected;

  bool _autoEndOnSpeechSilence = false;

  void setAutoEndOnSpeechSilence(bool enabled) {
    _autoEndOnSpeechSilence = enabled;
  }

  VadAudioMetrics? get lastVadMetrics => _lastVadMetrics;

  /// Sensitivity configuration resolved from Voice Recognition quality (Low/Medium/High)
  /// or an explicit test override.
  VadConfig get activeVadConfig =>
      _vadConfigOverride ??
      VadConfig.forRecognitionQuality(quality: selectedModel.value.quality);

  set vadConfigOverride(VadConfig? config) => _vadConfigOverride = config;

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

  /// Switch between Whisper Tiny (tiny.en), Base (base.en), and Small (small.en) models.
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

  /// Queries native Windows microphone availability (privacy consent, active
  /// capture endpoint, and endpoint mute flag). Returns null if the native
  /// channel is unavailable so callers can fall back cleanly.
  static Future<MicrophoneAvailabilityStatus?>
      queryWindowsMicrophoneStatus() async {
    if (kIsWeb || !Platform.isWindows) return null;
    try {
      final result = await _micStatusChannel
          .invokeMethod<Map<Object?, Object?>>('checkMicrophoneStatus');
      if (result == null) return null;
      final available = result['available'] == true;
      if (available) return MicrophoneAvailabilityStatus.available;
      final reason = result['reason']?.toString();
      if (reason == 'permission_denied') {
        return MicrophoneAvailabilityStatus.permissionDenied;
      }
      return MicrophoneAvailabilityStatus.disabledOrUnavailable;
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint('[WhisperSttService] Windows mic status check error: $e');
      return null;
    }
  }

  /// Checks current microphone availability without showing any UI.
  Future<MicrophoneAvailabilityStatus> checkMicrophoneAvailability() async {
    if (_isTestEnv) return MicrophoneAvailabilityStatus.available;

    if (!kIsWeb && Platform.isWindows) {
      final nativeStatus = await queryWindowsMicrophoneStatus();
      if (nativeStatus != null) {
        if (nativeStatus == MicrophoneAvailabilityStatus.available) {
          clearMicrophoneUnavailableError();
        }
        return nativeStatus;
      }

      try {
        final devices = await _audioRecorder.listInputDevices();
        if (devices.isEmpty) {
          return MicrophoneAvailabilityStatus.disabledOrUnavailable;
        }
        if (await _audioRecorder.hasPermission()) {
          clearMicrophoneUnavailableError();
          return MicrophoneAvailabilityStatus.available;
        }
        return MicrophoneAvailabilityStatus.permissionDenied;
      } catch (e) {
        debugPrint('[WhisperSttService] Windows device check error: $e');
        if (isMicrophoneUnavailableError(e)) {
          return MicrophoneAvailabilityStatus.disabledOrUnavailable;
        }
        return MicrophoneAvailabilityStatus.available;
      }
    }

    try {
      if (await _audioRecorder.hasPermission()) {
        clearMicrophoneUnavailableError();
        return MicrophoneAvailabilityStatus.available;
      }
      final status = await Permission.microphone.status;
      if (status.isGranted) {
        clearMicrophoneUnavailableError();
        return MicrophoneAvailabilityStatus.available;
      }
      return MicrophoneAvailabilityStatus.permissionDenied;
    } catch (e) {
      debugPrint('[WhisperSttService] Availability check error: $e');
      return MicrophoneAvailabilityStatus.permissionDenied;
    }
  }

  /// Clears a prior microphone-disabled error once access is restored.
  void clearMicrophoneUnavailableError() {
    if (errorMessage.value == SttConstants.microphoneDisabledMessage) {
      errorMessage.value = null;
      if (sttState.value == SttState.error) {
        sttState.value = SttState.idle;
        statusMessage.value = isModelReady.value
            ? '${selectedModel.value.label} ready (Offline)'
            : '${selectedModel.value.label} not downloaded';
      }
    }
  }

  /// Request and verify microphone permissions.
  Future<bool> checkMicrophonePermission() async {
    if (!kIsWeb && Platform.isWindows && !_isTestEnv) {
      final status = await checkMicrophoneAvailability();
      if (status == MicrophoneAvailabilityStatus.available) {
        clearMicrophoneUnavailableError();
        return true;
      }
      errorMessage.value = SttConstants.microphoneDisabledMessage;
      return false;
    }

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

  /// Sets script validation preference for the upcoming session transcription.
  void configureScriptExpectation({required bool expectLatinScript}) {
    _expectLatinScriptNext = expectLatinScript;
  }

  /// Cancels any in-flight STT inference so its result will be ignored cleanly.
  void cancelActiveTranscription() {
    _recordingGeneration++;
    _cleanupCurrentRecording();
    if (sttState.value == SttState.transcribing) {
      sttState.value = SttState.idle;
      errorMessage.value = null;
      statusMessage.value = isModelReady.value
          ? '${selectedModel.value.label} ready (Offline)'
          : '${selectedModel.value.label} not downloaded';
    }
  }

  /// Start recording voice input (16 kHz mono PCM16 stream with WAV fallback).
  Future<bool> startRecording({bool? autoEndOnSilence}) async {
    if (autoEndOnSilence != null) {
      _autoEndOnSpeechSilence = autoEndOnSilence;
    }
    if (sttState.value.isBusy) {
      errorMessage.value = sttState.value.isTranscribing
          ? 'Please wait, transcription is still in progress.'
          : 'Microphone is already recording.';
      return false;
    }

    _recordingGeneration++;
    _lastVadMetrics = null;
    lastRejectionReason.value = null;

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
      await _pcmStreamSubscription?.cancel();
      _pcmStreamSubscription = null;
      _liveVadBuffer?.clear();
      _currentRecordingPath = null;

      final liveBuffer = LiveVadRecorderBuffer(config: activeVadConfig);
      _liveVadBuffer = liveBuffer;
      _recordingStartedAt = DateTime.now();

      bool startedStream = false;
      try {
        final pcmStream = await _audioRecorder.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: SttConstants.sampleRateHz,
            numChannels: SttConstants.numChannels,
            echoCancel: true,
            noiseSuppress: true,
            autoGain: true,
          ),
        );
        _pcmStreamSubscription = pcmStream.listen(
          liveBuffer.addChunk,
          onError: (Object err) {
            debugPrint('[WhisperSttService] PCM stream note: $err');
          },
        );
        startedStream = true;
      } catch (streamErr) {
        debugPrint(
          '[WhisperSttService] startStream fallback to WAV file: $streamErr',
        );
        _liveVadBuffer = null;
        final tempDir = await getTemporaryDirectory();
        await tempDir.create(recursive: true);
        _currentRecordingPath = p.join(
          tempDir.path,
          'whisper_record_${DateTime.now().millisecondsSinceEpoch}.wav',
        );
        await _audioRecorder.start(
          const RecordConfig(
            encoder: AudioEncoder.wav,
            sampleRate: SttConstants.sampleRateHz,
            numChannels: SttConstants.numChannels,
            echoCancel: true,
            noiseSuppress: true,
            autoGain: true,
          ),
          path: _currentRecordingPath!,
        );
      }
      _isStreamRecording = startedStream;

      sttState.value = SttState.recording;
      errorMessage.value = null;
      recordingDuration.value = Duration.zero;
      statusMessage.value = 'Recording (${model.shortLabel})...';

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        recordingDuration.value += const Duration(seconds: 1);
      });

      _silenceMonitorTimer?.cancel();
      if (startedStream) {
        _silenceMonitorTimer = Timer.periodic(
          const Duration(milliseconds: 250),
          (timer) {
            if (sttState.value != SttState.recording ||
                !_isStreamRecording ||
                _liveVadBuffer == null) {
              timer.cancel();
              return;
            }
            if (_liveVadBuffer!.hasDetectedSpeech) {
              if (_autoEndOnSpeechSilence &&
                  _liveVadBuffer!.isEndOfSpeechDetected()) {
                timer.cancel();
                onSpeechEndDetected?.call();
              }
              return;
            }
            final start = _recordingStartedAt;
            if (start != null &&
                DateTime.now().difference(start).inMilliseconds >=
                    SttConstants.silenceAutoStopMs) {
              timer.cancel();
              onSilenceAutoStop?.call();
            }
          },
        );
      }

      return true;
    } catch (e) {
      debugPrint('[WhisperSttService] startRecording error: $e');
      errorMessage.value =
          (!kIsWeb && Platform.isWindows && isMicrophoneUnavailableError(e))
              ? SttConstants.microphoneDisabledMessage
              : 'Failed to start recording: $e';
      sttState.value = SttState.error;
      _liveVadBuffer?.clear();
      _liveVadBuffer = null;
      _isStreamRecording = false;
      await _pcmStreamSubscription?.cancel();
      _pcmStreamSubscription = null;
      _cleanupCurrentRecording();
      return false;
    }
  }

  /// Session-facing convenience wrapper allowing script expectation configuration.
  Future<String?> stopAndTranscribeForSession({
    bool expectLatinScript = true,
  }) {
    _expectLatinScriptNext = expectLatinScript;
    return stopAndTranscribe();
  }

  /// Stops recording, runs Gate 1 (VAD + silence trimming) BEFORE Whisper,
  /// transcribes speech with anti-hallucination parameters, and validates
  /// the text through Gate 2 ([TranscriptValidator]).
  Future<String?> stopAndTranscribe() async {
    if (sttState.value != SttState.recording) return null;

    final int generation = _recordingGeneration;
    final model = selectedModel.value;
    final startedAt = _recordingStartedAt;
    final elapsedMs = startedAt != null
        ? DateTime.now().difference(startedAt).inMilliseconds
        : SttConstants.minTapDurationMs + 1;

    _recordingTimer?.cancel();
    _recordingTimer = null;
    _silenceMonitorTimer?.cancel();
    _silenceMonitorTimer = null;

    final liveBuffer = _liveVadBuffer;
    final wasStreamRecording = _isStreamRecording;
    _liveVadBuffer = null;
    _isStreamRecording = false;
    _recordingStartedAt = null;

    String? stoppedPath;
    try {
      stoppedPath = await _audioRecorder.stop();
    } catch (e) {
      debugPrint('[WhisperSttService] Recorder stop error: $e');
    }
    try {
      await _pcmStreamSubscription?.cancel();
    } catch (_) {}
    _pcmStreamSubscription = null;

    if (generation != _recordingGeneration) {
      liveBuffer?.clear();
      _cleanupCurrentRecording();
      return null;
    }

    // Accidental rapid tap (< 300 ms): silent discard without calling Whisper
    if (elapsedMs < SttConstants.minTapDurationMs) {
      liveBuffer?.clear();
      _cleanupCurrentRecording();
      _lastVadMetrics = const VadAudioMetrics.empty('rapid_tap_cancelled');
      lastRejectionReason.value = 'rapid_tap_cancelled';
      errorMessage.value = null;
      sttState.value = SttState.idle;
      statusMessage.value = '${model.label} ready (Offline)';
      debugPrint('[WhisperSttService] Silent cancel: tap duration ${elapsedMs}ms');
      return null;
    }

    // --- Gate 1: Voice Activity Detection & Silence Trimming ---
    VadAnalysisResult vadResult;
    if (wasStreamRecording && liveBuffer != null) {
      vadResult = liveBuffer.finalizeAndAnalyze();
    } else {
      final rawWavPath = stoppedPath ?? _currentRecordingPath;
      if (rawWavPath == null || !File(rawWavPath).existsSync()) {
        _lastVadMetrics = const VadAudioMetrics.empty('no_audio_file');
        lastRejectionReason.value = 'no_audio_file';
        errorMessage.value = null;
        sttState.value = SttState.idle;
        statusMessage.value = '${model.label} ready (Offline)';
        _cleanupCurrentRecording();
        return null;
      }
      final rawBytes = await File(rawWavPath).readAsBytes();
      final pcmSamples = AudioVadAnalyzer.extractPcm16FromWav(rawBytes);
      vadResult = pcmSamples != null
          ? AudioVadAnalyzer.analyzePcm16(pcmSamples, config: activeVadConfig)
          : const VadAnalysisResult(metrics: VadAudioMetrics.empty('invalid_wav'));
    }

    _lastVadMetrics = vadResult.metrics;
    if (!vadResult.hasSpeech || vadResult.trimmedWavBytes == null) {
      final reason = vadResult.metrics.rejectionReason ?? 'vad_no_speech';
      lastRejectionReason.value = reason;
      errorMessage.value = null;
      sttState.value = SttState.idle;
      statusMessage.value = '${model.label} ready (Offline)';
      _cleanupCurrentRecording();
      debugPrint(
        '[WhisperSttService] Gate 1 discarded audio ($reason, voiced=${vadResult.metrics.speechDurationMs}ms, peak=${vadResult.metrics.peakRms.toStringAsFixed(4)}, floor=${vadResult.metrics.noiseFloorRms.toStringAsFixed(4)})',
      );
      return null;
    }

    // Write only trimmed speech audio to temp WAV for Whisper inference
    String? trimmedWavPath;
    try {
      final tempDir = await getTemporaryDirectory();
      await tempDir.create(recursive: true);
      trimmedWavPath = p.join(
        tempDir.path,
        'whisper_trimmed_${DateTime.now().millisecondsSinceEpoch}.wav',
      );
      await File(trimmedWavPath).writeAsBytes(
        vadResult.trimmedWavBytes!,
        flush: true,
      );
      // Clean original raw file if WAV fallback wrote a separate file
      if (_currentRecordingPath != null && _currentRecordingPath != trimmedWavPath) {
        _cleanupCurrentRecording();
      }
      _currentRecordingPath = trimmedWavPath;

      if (generation != _recordingGeneration) {
        _cleanupCurrentRecording();
        return null;
      }

      sttState.value = SttState.transcribing;
      statusMessage.value = 'Transcribing offline with ${model.label}...';

      if (_activeLoadedModel != null && _activeLoadedModel != model) {
        await _releaseNativeModel();
      }
      _activeLoadedModel = model;

      String transcription;
      double? noSpeechProb;
      double? avgLogProb;

      if (!kIsWeb && Platform.isWindows) {
        final modelPath = await getModelPath(model);
        final response = await _callWindowsWhisperNative({
          '@type': 'getTextFromWavFile',
          'audio': trimmedWavPath,
          'model': modelPath,
          'is_translate': false,
          'threads': 4,
          'is_verbose': false,
          'language': 'en',
          'is_special_tokens': false,
          'is_no_timestamps': false,
          'n_processors': 1,
          'split_on_word': false,
          'no_fallback': false,
          'is_realtime': false,
          'diarize': false,
          'speed_up': false,
          'no_context': true,
          'max_context': 0,
          'suppress_non_speech_tokens': true,
          'keep_model_loaded': true,
        });
        if (response['text'] == null && response['message'] != null) {
          throw Exception(response['message']);
        }
        transcription = (response['text'] as String? ?? '').trim();
        noSpeechProb = (response['no_speech_prob'] as num?)?.toDouble();
        avgLogProb = (response['avg_logprob'] as num?)?.toDouble();
      } else {
        final result = await _whisperController.transcribe(
          model: model.whisperModel,
          audioPath: trimmedWavPath,
          lang: 'en',
          noContext: true,
          maxContext: 0,
          withSegments: true,
          keepModelLoaded: true,
          suppressNonSpeechTokens: true,
          splitOnWord: false,
        );
        transcription = result?.transcription.text.trim() ?? '';
      }

      _cleanupCurrentRecording();

      if (generation != _recordingGeneration) {
        return null;
      }

      // --- Gate 2: Hallucination & Confidence Transcript Validation ---
      final validation = TranscriptValidator.validate(
        transcription,
        vadMetrics: vadResult.metrics,
        noSpeechProb: noSpeechProb,
        avgLogProb: avgLogProb,
        expectLatinScript: _expectLatinScriptNext,
      );

      if (validation.isValid) {
        lastRejectionReason.value = null;
        lastTranscribedText.value = validation.cleanedText;
        sttState.value = SttState.success;
        errorMessage.value = null;
        statusMessage.value = '${model.label} ready (Offline)';
        return validation.cleanedText;
      } else {
        lastRejectionReason.value = validation.rejectionReason;
        errorMessage.value = null;
        sttState.value = SttState.idle;
        statusMessage.value = '${model.label} ready (Offline)';
        debugPrint(
          '[WhisperSttService] Gate 2 rejected transcript (${validation.rejectionReason}): raw="$transcription"',
        );
        return null;
      }
    } catch (e) {
      debugPrint('[WhisperSttService] Transcription error: $e');
      _cleanupCurrentRecording();
      if (generation != _recordingGeneration) {
        return null;
      }
      errorMessage.value = 'Offline transcription error: $e';
      sttState.value = SttState.error;
      statusMessage.value = '${model.label} transcription error';
      return null;
    }
  }

  /// Validates [rawText] through [TranscriptValidator], returning sanitized
  /// text or `null` when rejected.
  static String? cleanAndValidateTranscript(
    String rawText, {
    VadAudioMetrics? vadMetrics,
    bool expectLatinScript = true,
  }) {
    final result = TranscriptValidator.validate(
      rawText,
      vadMetrics: vadMetrics,
      expectLatinScript: expectLatinScript,
    );
    return result.isValid ? result.cleanedText : null;
  }

  /// Cancel current recording or in-flight STT without submitting anything.
  Future<void> cancelRecording() async {
    _recordingGeneration++;
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _silenceMonitorTimer?.cancel();
    _silenceMonitorTimer = null;
    _liveVadBuffer?.clear();
    _liveVadBuffer = null;
    _isStreamRecording = false;
    _recordingStartedAt = null;
    try {
      await _audioRecorder.stop();
    } catch (_) {}
    try {
      await _pcmStreamSubscription?.cancel();
    } catch (_) {}
    _pcmStreamSubscription = null;
    _cleanupCurrentRecording();
    sttState.value = SttState.idle;
    errorMessage.value = null;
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
    _recordingGeneration++;
    _recordingTimer?.cancel();
    _silenceMonitorTimer?.cancel();
    _downloadCancelToken?.cancel();
    _liveVadBuffer?.clear();
    _liveVadBuffer = null;
    unawaited(_pcmStreamSubscription?.cancel());
    _pcmStreamSubscription = null;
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
