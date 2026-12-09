import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io'
    show
        Platform,
        InternetAddress,
        SocketException,
        Process,
        ProcessStartMode,
        File;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, kIsWeb, visibleForTesting;
import 'package:flutter/material.dart' show IconData, Icons;
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path/path.dart' as p;
import '../core/utils/secure_storage_util.dart';
import '../core/utils/text_sanitizer.dart';
import '../data/database/app_database.dart';
import '../data/enums/ai_provider.dart';
import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import '../modules/profile/controllers/profile_controller.dart';
import '../modules/review_feedback/controllers/review_feedback_controller.dart';
import '../modules/session/controllers/session_controller.dart';
import 'prompt_templates.dart';
import 'transcript_evaluator.dart'
    show SessionEvaluationResult, SpeakingMetricsSummary, TranscriptEvaluator;

/// Result returned from testing an AI Provider connection.
class AiConnectionResult {
  final bool isSuccess;
  final String message;
  final int? latencyMs;
  final List<String> availableModels;

  const AiConnectionResult({
    required this.isSuccess,
    required this.message,
    this.latencyMs,
    this.availableModels = const [],
  });

  factory AiConnectionResult.success({
    required String message,
    int? latencyMs,
    List<String> models = const [],
  }) {
    return AiConnectionResult(
      isSuccess: true,
      message: message,
      latencyMs: latencyMs,
      availableModels: models,
    );
  }

  factory AiConnectionResult.failure(String message) {
    return AiConnectionResult(isSuccess: false, message: message);
  }
}

/// Status of Ollama installation detection on user's machine.
class OllamaInstallationStatus {
  final bool isInstalled;
  final String? version;
  final String? binaryPath;
  final bool isServiceRunning;
  final String? errorMessage;

  const OllamaInstallationStatus({
    required this.isInstalled,
    this.version,
    this.binaryPath,
    required this.isServiceRunning,
    this.errorMessage,
  });
}

/// Detailed information about an installed Ollama model.
class OllamaModelDetails {
  final String name;
  final int? sizeBytes;
  final String? parameterSize;
  final String? family;
  final String? quantizationLevel;
  final DateTime? modifiedAt;

  const OllamaModelDetails({
    required this.name,
    this.sizeBytes,
    this.parameterSize,
    this.family,
    this.quantizationLevel,
    this.modifiedAt,
  });

  String get formattedSize {
    if (sizeBytes == null || sizeBytes! <= 0) return '';
    if (sizeBytes! >= 1024 * 1024 * 1024) {
      return '${(sizeBytes! / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    } else {
      return '${(sizeBytes! / (1024 * 1024)).toStringAsFixed(0)} MB';
    }
  }

  String get summaryLabel {
    final size = formattedSize;
    return size.isNotEmpty ? '$name ($size)' : name;
  }
}

/// Detailed information about an available OpenRouter model.
class OpenRouterModelDetails {
  final String id;
  final String name;
  final int? contextLength;
  final double? promptPrice;
  final double? completionPrice;
  final String? description;

  const OpenRouterModelDetails({
    required this.id,
    required this.name,
    this.contextLength,
    this.promptPrice,
    this.completionPrice,
    this.description,
  });

  bool get isFree =>
      (promptPrice == null && completionPrice == null) ||
      ((promptPrice ?? 0) == 0 && (completionPrice ?? 0) == 0);

  String get formattedPricing {
    if (isFree) return 'Free';
    final pPerM = ((promptPrice ?? 0) * 1000000).toStringAsFixed(2);
    return '\$$pPerM/1M tokens';
  }

  String get formattedContext {
    if (contextLength == null || contextLength! <= 0) return '';
    if (contextLength! >= 1024) {
      return '${(contextLength! / 1024).round()}k ctx';
    }
    return '$contextLength ctx';
  }
}

/// Result of testing real model inference.
class ModelInferenceTestResult {
  final bool isSuccess;
  final String? responseText;
  final int? latencyMs;
  final String? errorMessage;

  const ModelInferenceTestResult({
    required this.isSuccess,
    this.responseText,
    this.latencyMs,
    this.errorMessage,
  });

  factory ModelInferenceTestResult.success({
    required String responseText,
    int? latencyMs,
  }) {
    return ModelInferenceTestResult(
      isSuccess: true,
      responseText: responseText,
      latencyMs: latencyMs,
    );
  }

  factory ModelInferenceTestResult.failure(String error) {
    return ModelInferenceTestResult(isSuccess: false, errorMessage: error);
  }
}

/// Custom exception thrown when AI operations fail.
class AiException implements Exception {
  final String message;
  final int? statusCode;
  final AiProvider? provider;

  const AiException(this.message, {this.statusCode, this.provider});

  @override
  String toString() => message;
}

/// Categorized failure reasons when verifying AI provider and model before session startup.
enum AiVerificationFailureReason {
  providerDisconnected,
  internetUnavailable,
  invalidApiKey,
  modelUnreachable,
  unknown;

  String get defaultTitle {
    switch (this) {
      case AiVerificationFailureReason.providerDisconnected:
        return 'Provider Disconnected';
      case AiVerificationFailureReason.internetUnavailable:
        return 'Internet Unavailable';
      case AiVerificationFailureReason.invalidApiKey:
        return 'Invalid API Key';
      case AiVerificationFailureReason.modelUnreachable:
        return 'AI Model Unreachable';
      case AiVerificationFailureReason.unknown:
        return 'AI Provider Unavailable';
    }
  }

  IconData get icon {
    switch (this) {
      case AiVerificationFailureReason.providerDisconnected:
        return Icons.link_off_rounded;
      case AiVerificationFailureReason.internetUnavailable:
        return Icons.wifi_off_rounded;
      case AiVerificationFailureReason.invalidApiKey:
        return Icons.key_off_rounded;
      case AiVerificationFailureReason.modelUnreachable:
        return Icons.warning_amber_rounded;
      case AiVerificationFailureReason.unknown:
        return Icons.cloud_off_rounded;
    }
  }
}

/// Result returned when verifying active AI provider and model availability before starting a session.
class AiVerificationResult {
  final bool isAvailable;
  final String providerName;
  final String? modelName;
  final AiVerificationFailureReason failureReason;
  final String? errorMessage;
  final String? suggestion;

  const AiVerificationResult({
    required this.isAvailable,
    required this.providerName,
    this.modelName,
    this.failureReason = AiVerificationFailureReason.unknown,
    this.errorMessage,
    this.suggestion,
  });

  const AiVerificationResult.success({
    required this.providerName,
    required this.modelName,
  }) : isAvailable = true,
       failureReason = AiVerificationFailureReason.unknown,
       errorMessage = null,
       suggestion = null;

  const AiVerificationResult.failure({
    required this.providerName,
    this.modelName,
    this.failureReason = AiVerificationFailureReason.unknown,
    required this.errorMessage,
    this.suggestion,
  }) : isAvailable = false;
}

class AiService extends GetxService {
  static AiService get to => Get.find<AiService>();

  Dio _dio;

  AiService({Dio? customDio})
    : _dio =
          customDio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 45),
              sendTimeout: const Duration(seconds: 15),
            ),
          );

  Dio get dio => _dio;
  void setDio(Dio d) => _dio = d;

  GetStorage? _storage;
  final Map<String, dynamic> _inMemoryStorage = {};

  // Storage keys
  static const String _keyActiveProvider = 'ai_active_provider';
  static const String _keyOllamaBaseUrl = 'ai_ollama_base_url';
  static const String _keyOllamaModel = 'ai_ollama_model';
  static const String _keyOllamaApiKeyEnc = 'ai_ollama_api_key_enc';
  static const String _keyOpenRouterBaseUrl = 'ai_openrouter_base_url';
  static const String _keyOpenRouterModel = 'ai_openrouter_model';
  static const String _keyOpenRouterApiKeyEnc = 'ai_openrouter_api_key_enc';

  // Reactive state
  final Rx<AiProvider> activeProvider = AiProvider.ollama.obs;

  // Ollama configuration
  final RxString ollamaBaseUrl = 'http://localhost:11434'.obs;
  final RxString ollamaModel = 'llama3.2'.obs;
  final RxString ollamaApiKey = ''.obs;

  // OpenRouter configuration
  final RxString openRouterBaseUrl = 'https://openrouter.ai/api/v1'.obs;
  final RxString openRouterModel = 'google/gemma-4-26b-a4b-it:free'.obs;
  final RxString openRouterApiKey = ''.obs;

  // Status & discovery observables
  final RxBool isTestingConnection = false.obs;
  final RxBool isFetchingModels = false.obs;
  final RxBool isGenerating = false.obs;
  final RxnString lastConnectionStatus = RxnString();
  final RxnBool lastConnectionSuccess = RxnBool();
  final RxnString lastErrorMessage = RxnString();

  final RxList<String> availableOllamaModels = <String>[].obs;
  final RxList<String> availableOpenRouterModels = <String>[].obs;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  // --- Getters for active configuration ---
  String get currentBaseUrl => activeProvider.value == AiProvider.ollama
      ? ollamaBaseUrl.value
      : openRouterBaseUrl.value;

  String get currentModel => activeProvider.value == AiProvider.ollama
      ? ollamaModel.value
      : openRouterModel.value;

  String get currentApiKey => activeProvider.value == AiProvider.ollama
      ? ollamaApiKey.value
      : openRouterApiKey.value;

  bool get isConfigured {
    if (activeProvider.value == AiProvider.ollama) {
      return ollamaBaseUrl.value.trim().isNotEmpty &&
          ollamaModel.value.trim().isNotEmpty;
    } else {
      return openRouterBaseUrl.value.trim().isNotEmpty &&
          openRouterModel.value.trim().isNotEmpty &&
          openRouterApiKey.value.trim().isNotEmpty;
    }
  }

  Future<AiService> init() async {
    _initStorage();
    _loadSettings();
    await loadSettingsFromDatabase();
    return this;
  }

  void initSync() {
    _initStorage();
    _loadSettings();
    loadSettingsFromDatabase();
  }

  void _initStorage() {
    if (_isTestEnv) {
      _storage = null;
      return;
    }
    try {
      _storage = GetStorage();
    } catch (e) {
      debugPrint('[AiService] GetStorage init fallback: $e');
      _storage = null;
    }
  }

  T? _read<T>(String key) =>
      _storage != null ? _storage!.read<T>(key) : _inMemoryStorage[key] as T?;

  void _write(String key, dynamic value) {
    if (_storage != null) {
      _storage!.write(key, value);
    } else {
      _inMemoryStorage[key] = value;
    }
  }

  void _loadSettings() {
    try {
      final providerStr = _read<String>(_keyActiveProvider);
      if (providerStr != null) {
        activeProvider.value = providerStr == AiProvider.openRouter.name
            ? AiProvider.openRouter
            : AiProvider.ollama;
      }

      // Ollama
      final oUrl = _read<String>(_keyOllamaBaseUrl);
      if (oUrl != null && oUrl.isNotEmpty) {
        ollamaBaseUrl.value = oUrl;
      }

      final oModel = _read<String>(_keyOllamaModel);
      if (oModel != null && oModel.isNotEmpty) {
        ollamaModel.value = oModel;
      }

      final oKeyEnc = _read<String>(_keyOllamaApiKeyEnc);
      if (oKeyEnc != null && oKeyEnc.isNotEmpty) {
        ollamaApiKey.value = SecureStorageUtil.decrypt(oKeyEnc);
      }

      // OpenRouter
      final orUrl = _read<String>(_keyOpenRouterBaseUrl);
      if (orUrl != null && orUrl.isNotEmpty) {
        openRouterBaseUrl.value = orUrl;
      }

      final orModel = _read<String>(_keyOpenRouterModel);
      if (orModel != null && orModel.isNotEmpty) {
        openRouterModel.value = orModel;
      }

      final orKeyEnc = _read<String>(_keyOpenRouterApiKeyEnc);
      if (orKeyEnc != null && orKeyEnc.isNotEmpty) {
        openRouterApiKey.value = SecureStorageUtil.decrypt(orKeyEnc);
      }
    } catch (e) {
      debugPrint('[AiService] Error loading stored AI settings: $e');
    }
  }

  /// Asynchronously loads stored settings from SQLite database to ensure unified persistent source of truth.
  Future<void> loadSettingsFromDatabase({bool forceInTest = false}) async {
    if (_isTestEnv && !forceInTest) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final dao = AppDatabase.instance.appSettingsDao;
      final providerStr = await dao.getSetting(_keyActiveProvider);
      if (providerStr != null && providerStr.isNotEmpty) {
        activeProvider.value = providerStr == AiProvider.openRouter.name
            ? AiProvider.openRouter
            : AiProvider.ollama;
      }

      final oUrl = await dao.getSetting(_keyOllamaBaseUrl);
      if (oUrl != null && oUrl.isNotEmpty) {
        ollamaBaseUrl.value = oUrl;
      }

      final oModel = await dao.getSetting(_keyOllamaModel);
      if (oModel != null && oModel.isNotEmpty) {
        ollamaModel.value = oModel;
      }

      final oKeyEnc = await dao.getSetting(_keyOllamaApiKeyEnc);
      if (oKeyEnc != null && oKeyEnc.isNotEmpty) {
        ollamaApiKey.value = SecureStorageUtil.decrypt(oKeyEnc);
      }

      final orUrl = await dao.getSetting(_keyOpenRouterBaseUrl);
      if (orUrl != null && orUrl.isNotEmpty) {
        openRouterBaseUrl.value = orUrl;
      }

      final orModel = await dao.getSetting(_keyOpenRouterModel);
      if (orModel != null && orModel.isNotEmpty) {
        openRouterModel.value = orModel;
      }

      final orKeyEnc = await dao.getSetting(_keyOpenRouterApiKeyEnc);
      if (orKeyEnc != null && orKeyEnc.isNotEmpty) {
        openRouterApiKey.value = SecureStorageUtil.decrypt(orKeyEnc);
      }
    } catch (e) {
      debugPrint('[AiService] Note loading settings from SQLite: $e');
    }
  }

  void _saveSettings() {
    try {
      _write(_keyActiveProvider, activeProvider.value.name);
      _write(_keyOllamaBaseUrl, ollamaBaseUrl.value);
      _write(_keyOllamaModel, ollamaModel.value);
      _write(
        _keyOllamaApiKeyEnc,
        SecureStorageUtil.encrypt(ollamaApiKey.value),
      );

      _write(_keyOpenRouterBaseUrl, openRouterBaseUrl.value);
      _write(_keyOpenRouterModel, openRouterModel.value);
      _write(
        _keyOpenRouterApiKeyEnc,
        SecureStorageUtil.encrypt(openRouterApiKey.value),
      );

      _saveSettingsToDb();
    } catch (e) {
      debugPrint('[AiService] Error saving AI settings: $e');
    }
  }

  Future<void> _saveSettingsToDb() async {
    if (_isTestEnv) return;
    try {
      if (AppDatabase.instance.isInitialized) {
        final dao = AppDatabase.instance.appSettingsDao;
        await dao.setSetting(_keyActiveProvider, activeProvider.value.name);
        await dao.setSetting(_keyOllamaBaseUrl, ollamaBaseUrl.value);
        await dao.setSetting(_keyOllamaModel, ollamaModel.value);
        await dao.setSetting(
          _keyOllamaApiKeyEnc,
          SecureStorageUtil.encrypt(ollamaApiKey.value),
        );
        await dao.setSetting(_keyOpenRouterBaseUrl, openRouterBaseUrl.value);
        await dao.setSetting(_keyOpenRouterModel, openRouterModel.value);
        await dao.setSetting(
          _keyOpenRouterApiKeyEnc,
          SecureStorageUtil.encrypt(openRouterApiKey.value),
        );
      }
    } catch (e) {
      debugPrint('[AiService] Note saving settings to SQLite: $e');
    }
  }

  // --- Provider Configuration Mutators ---

  void setActiveProvider(AiProvider provider) {
    activeProvider.value = provider;
    _saveSettings();
  }

  void setOllamaBaseUrl(String url) {
    ollamaBaseUrl.value = _normalizeUrl(url);
    _saveSettings();
  }

  void setOllamaModel(String model) {
    ollamaModel.value = model.trim();
    _saveSettings();
  }

  void setOllamaApiKey(String key) {
    ollamaApiKey.value = key.trim();
    _saveSettings();
  }

  void setOpenRouterBaseUrl(String url) {
    openRouterBaseUrl.value = _normalizeUrl(url);
    _saveSettings();
  }

  void setOpenRouterModel(String model) {
    openRouterModel.value = model.trim();
    _saveSettings();
  }

  void setOpenRouterApiKey(String key) {
    openRouterApiKey.value = key.trim();
    _saveSettings();
  }

  void resetToDefaults({AiProvider? provider}) {
    if (provider == null || provider == AiProvider.ollama) {
      ollamaBaseUrl.value = AiProvider.ollama.defaultBaseUrl;
      ollamaModel.value = AiProvider.ollama.defaultModel;
      ollamaApiKey.value = '';
    }
    if (provider == null || provider == AiProvider.openRouter) {
      openRouterBaseUrl.value = AiProvider.openRouter.defaultBaseUrl;
      openRouterModel.value = AiProvider.openRouter.defaultModel;
      openRouterApiKey.value = '';
    }
    if (provider == null) {
      activeProvider.value = AiProvider.ollama;
    }
    lastConnectionStatus.value = null;
    lastConnectionSuccess.value = null;
    _saveSettings();
  }

  String _normalizeUrl(String url) {
    var trimmed = url.trim();
    if (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (trimmed.isNotEmpty &&
        !trimmed.startsWith('http://') &&
        !trimmed.startsWith('https://')) {
      trimmed = 'http://$trimmed';
    }
    return trimmed;
  }

  // --- Connection Testing ---

  Future<AiConnectionResult> testConnection({
    AiProvider? provider,
    String? baseUrl,
    String? apiKey,
    String? model,
  }) async {
    final targetProvider = provider ?? activeProvider.value;
    final targetUrl = _normalizeUrl(
      baseUrl ??
          (targetProvider == AiProvider.ollama
              ? ollamaBaseUrl.value
              : openRouterBaseUrl.value),
    );
    final targetKey =
        apiKey ??
        (targetProvider == AiProvider.ollama
            ? ollamaApiKey.value
            : openRouterApiKey.value);
    final targetModel =
        model ??
        (targetProvider == AiProvider.ollama
            ? ollamaModel.value
            : openRouterModel.value);

    isTestingConnection.value = true;
    lastConnectionStatus.value =
        'Testing connection to ${targetProvider.shortLabel}...';
    lastConnectionSuccess.value = null;

    try {
      final stopwatch = Stopwatch()..start();

      if (targetProvider == AiProvider.ollama) {
        if (targetUrl.isEmpty) {
          throw const AiException(
            'Ollama Base URL cannot be empty.',
            provider: AiProvider.ollama,
          );
        }

        final models = await _fetchOllamaModels(targetUrl);
        stopwatch.stop();

        final hasTargetModel =
            targetModel.isNotEmpty &&
            (models.contains(targetModel) ||
                models.any((m) => m.startsWith(targetModel)));
        final modelNote = models.isEmpty
            ? ' (No local models found yet. Pull one via `ollama pull ${targetModel.isNotEmpty ? targetModel : "llama3.2"}`)'
            : (hasTargetModel
                  ? ' • Model "$targetModel" is installed'
                  : ' • ${models.length} model(s) installed');

        final result = AiConnectionResult.success(
          message:
              'Connected to Ollama in ${stopwatch.elapsedMilliseconds}ms$modelNote',
          latencyMs: stopwatch.elapsedMilliseconds,
          models: models,
        );
        lastConnectionStatus.value = result.message;
        lastConnectionSuccess.value = true;
        return result;
      } else {
        if (targetKey.isEmpty) {
          throw const AiException(
            'OpenRouter API key is required. Please paste your API key in Settings.',
            statusCode: 401,
            provider: AiProvider.openRouter,
          );
        }

        await validateOpenRouterKey(targetKey, baseUrl: targetUrl);
        final models = await _fetchOpenRouterModels(targetUrl, targetKey);
        stopwatch.stop();

        final result = AiConnectionResult.success(
          message:
              'Connected to OpenRouter in ${stopwatch.elapsedMilliseconds}ms (${models.length} models accessible)',
          latencyMs: stopwatch.elapsedMilliseconds,
          models: models,
        );
        lastConnectionStatus.value = result.message;
        lastConnectionSuccess.value = true;
        return result;
      }
    } on AiException catch (e) {
      lastConnectionStatus.value = e.message;
      lastConnectionSuccess.value = false;
      return AiConnectionResult.failure(e.message);
    } on DioException catch (e) {
      final friendlyMsg = _formatDioError(e, targetProvider, targetUrl);
      lastConnectionStatus.value = friendlyMsg;
      lastConnectionSuccess.value = false;
      return AiConnectionResult.failure(friendlyMsg);
    } catch (e) {
      final msg = 'Connection error: $e';
      lastConnectionStatus.value = msg;
      lastConnectionSuccess.value = false;
      return AiConnectionResult.failure(msg);
    } finally {
      isTestingConnection.value = false;
    }
  }

  // --- Session Pre-Flight Verification ---

  @visibleForTesting
  bool? mockVerificationSuccess;
  @visibleForTesting
  String? mockVerificationError;
  @visibleForTesting
  String? mockVerificationSuggestion;
  @visibleForTesting
  AiVerificationFailureReason? mockVerificationReason;

  /// Verifies that the selected AI provider (Ollama or OpenRouter) is connected,
  /// the user's selected model is available, and the API is reachable before starting a session.
  /// If disconnected, internet unavailable, API key invalid, or model unreachable,
  /// session startup will be blocked with a clear diagnostic error message.
  Future<AiVerificationResult> verifyActiveProviderAndModel() async {
    if (mockVerificationSuccess != null) {
      if (mockVerificationSuccess == true) {
        return AiVerificationResult.success(
          providerName: activeProvider.value.displayName,
          modelName: currentModel,
        );
      } else {
        return AiVerificationResult.failure(
          providerName: activeProvider.value.displayName,
          modelName: currentModel,
          failureReason:
              mockVerificationReason ?? AiVerificationFailureReason.unknown,
          errorMessage:
              mockVerificationError ?? 'AI connection verification failed.',
          suggestion:
              mockVerificationSuggestion ??
              'Check your settings or network connectivity.',
        );
      }
    }

    final provider = activeProvider.value;
    final model = currentModel.trim();

    if (model.isEmpty) {
      return AiVerificationResult.failure(
        providerName: provider.displayName,
        failureReason: AiVerificationFailureReason.modelUnreachable,
        errorMessage: 'No AI model has been selected.',
        suggestion:
            'Please select a model in Settings before starting a session.',
      );
    }

    if (provider == AiProvider.ollama) {
      final url = _normalizeUrl(ollamaBaseUrl.value);
      if (url.isEmpty) {
        return const AiVerificationResult.failure(
          providerName: 'Ollama',
          failureReason: AiVerificationFailureReason.providerDisconnected,
          errorMessage: 'Ollama Base URL is not configured.',
          suggestion: 'Please configure the Ollama Base URL in Settings.',
        );
      }

      try {
        final models = await _fetchOllamaModels(url);
        if (models.isEmpty) {
          return AiVerificationResult.failure(
            providerName: 'Ollama',
            modelName: model,
            failureReason: AiVerificationFailureReason.modelUnreachable,
            errorMessage: 'No models found in local Ollama instance.',
            suggestion:
                'Install $model with `ollama pull $model` or choose another installed model in Settings.',
          );
        }

        final targetLower = model.toLowerCase();
        final hasModel = models.any((m) {
          final mLower = m.toLowerCase().trim();
          return mLower == targetLower ||
              mLower.startsWith('$targetLower:') ||
              targetLower.startsWith('$mLower:') ||
              mLower.startsWith(targetLower);
        });

        if (!hasModel) {
          return AiVerificationResult.failure(
            providerName: 'Ollama',
            modelName: model,
            failureReason: AiVerificationFailureReason.modelUnreachable,
            errorMessage: 'Model "$model" is not installed in Ollama.',
            suggestion:
                'Run `ollama pull $model` or choose an installed model in Settings.',
          );
        }

        return AiVerificationResult.success(
          providerName: 'Ollama',
          modelName: model,
        );
      } on DioException catch (e) {
        final isTimeout =
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.receiveTimeout;
        final isConnError = e.type == DioExceptionType.connectionError;
        final reason = (isTimeout || isConnError)
            ? AiVerificationFailureReason.providerDisconnected
            : (e.response?.statusCode == 404
                  ? AiVerificationFailureReason.modelUnreachable
                  : AiVerificationFailureReason.unknown);

        final shortError = (isTimeout || isConnError)
            ? 'Cannot connect to Ollama at $url.'
            : (e.response?.statusCode == 404
                  ? 'Model "$model" or endpoint not found on Ollama.'
                  : 'Ollama returned error (${e.response?.statusCode ?? "network"}).');

        return AiVerificationResult.failure(
          providerName: 'Ollama',
          modelName: model,
          failureReason: reason,
          errorMessage: shortError,
          suggestion:
              'Ensure Ollama is running (`ollama serve`) and accessible.',
        );
      } catch (e) {
        return AiVerificationResult.failure(
          providerName: 'Ollama',
          modelName: model,
          failureReason: AiVerificationFailureReason.providerDisconnected,
          errorMessage: 'Cannot connect to Ollama: $e',
          suggestion:
              'Ensure Ollama is running (`ollama serve`) and accessible.',
        );
      }
    } else {
      // OpenRouter: Check Internet Connectivity first
      if (!kIsWeb) {
        try {
          final lookup = await InternetAddress.lookup(
            'openrouter.ai',
          ).timeout(const Duration(seconds: 4));
          if (lookup.isEmpty || lookup[0].rawAddress.isEmpty) {
            return const AiVerificationResult.failure(
              providerName: 'OpenRouter',
              failureReason: AiVerificationFailureReason.internetUnavailable,
              errorMessage: 'No internet connection detected.',
              suggestion: 'Please check your network connection and try again.',
            );
          }
        } on SocketException catch (_) {
          return const AiVerificationResult.failure(
            providerName: 'OpenRouter',
            failureReason: AiVerificationFailureReason.internetUnavailable,
            errorMessage: 'Internet connection is unavailable.',
            suggestion: 'Please check your network connection and try again.',
          );
        } on TimeoutException catch (_) {
          return const AiVerificationResult.failure(
            providerName: 'OpenRouter',
            failureReason: AiVerificationFailureReason.internetUnavailable,
            errorMessage: 'Network connection timed out.',
            suggestion: 'Please check your internet connection speed.',
          );
        } catch (_) {}
      }

      // Check API Key Presence
      final key = openRouterApiKey.value.trim();
      if (key.isEmpty) {
        return const AiVerificationResult.failure(
          providerName: 'OpenRouter',
          failureReason: AiVerificationFailureReason.invalidApiKey,
          errorMessage: 'OpenRouter API key is missing.',
          suggestion: 'Please enter your API key in Settings.',
        );
      }

      final url = _normalizeUrl(openRouterBaseUrl.value);
      try {
        final List<String> models;
        if (availableOpenRouterModels.isNotEmpty) {
          models = availableOpenRouterModels.toList();
        } else {
          models = await _fetchOpenRouterModels(url, key);
          if (models.isNotEmpty) {
            availableOpenRouterModels.assignAll(models);
          }
        }

        if (models.isEmpty) {
          return const AiVerificationResult.failure(
            providerName: 'OpenRouter',
            failureReason: AiVerificationFailureReason.modelUnreachable,
            errorMessage: 'No models returned for this OpenRouter account.',
            suggestion: 'Check your API key permissions and credit balance.',
          );
        }

        final targetLower = model.toLowerCase();
        final hasModel = models.any((m) {
          final mLower = m.toLowerCase().trim();
          return mLower == targetLower ||
              mLower.endsWith('/$targetLower') ||
              mLower.contains(targetLower);
        });

        if (!hasModel && models.length > 5) {
          return AiVerificationResult.failure(
            providerName: 'OpenRouter',
            modelName: model,
            failureReason: AiVerificationFailureReason.modelUnreachable,
            errorMessage: 'Model "$model" is not accessible on your account.',
            suggestion: 'Choose an available model in Settings.',
          );
        }

        return AiVerificationResult.success(
          providerName: 'OpenRouter',
          modelName: model,
        );
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == 401 || status == 403) {
          return const AiVerificationResult.failure(
            providerName: 'OpenRouter',
            failureReason: AiVerificationFailureReason.invalidApiKey,
            errorMessage: 'Invalid OpenRouter API key.',
            suggestion: 'Please verify or update your API key in Settings.',
          );
        }

        if (status == 429) {
          return const AiVerificationResult.failure(
            providerName: 'OpenRouter',
            failureReason: AiVerificationFailureReason.unknown,
            errorMessage: 'OpenRouter rate limit reached (429).',
            suggestion:
                'Please wait a moment before starting your session or check your account limits.',
          );
        }

        if (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout) {
          return const AiVerificationResult.failure(
            providerName: 'OpenRouter',
            failureReason: AiVerificationFailureReason.providerDisconnected,
            errorMessage: 'Connection timed out contacting OpenRouter.',
            suggestion: 'Please check your network and try again.',
          );
        }

        if (e.type == DioExceptionType.connectionError) {
          return const AiVerificationResult.failure(
            providerName: 'OpenRouter',
            failureReason: AiVerificationFailureReason.internetUnavailable,
            errorMessage: 'Unable to reach OpenRouter.',
            suggestion: 'Please check your internet connection.',
          );
        }

        final errorMsg = _formatDioError(e, provider, url);
        return AiVerificationResult.failure(
          providerName: 'OpenRouter',
          modelName: model,
          failureReason: AiVerificationFailureReason.unknown,
          errorMessage: errorMsg,
          suggestion: 'Check your network and Settings.',
        );
      } catch (e) {
        return AiVerificationResult.failure(
          providerName: 'OpenRouter',
          modelName: model,
          failureReason: AiVerificationFailureReason.providerDisconnected,
          errorMessage: 'Cannot connect to OpenRouter: $e',
          suggestion: 'Check your internet connection and API key in Settings.',
        );
      }
    }
  }

  // --- Model Discovery & Fetching ---

  Future<List<String>> fetchAvailableModels({AiProvider? provider}) async {
    final targetProvider = provider ?? activeProvider.value;
    isFetchingModels.value = true;

    try {
      if (targetProvider == AiProvider.ollama) {
        final models = await _fetchOllamaModels(ollamaBaseUrl.value);
        availableOllamaModels.assignAll(models);
        return models;
      } else {
        if (openRouterApiKey.value.trim().isEmpty) {
          throw const AiException(
            'Please enter your OpenRouter API key in Settings to fetch available models.',
            statusCode: 401,
            provider: AiProvider.openRouter,
          );
        }
        final models = await _fetchOpenRouterModels(
          openRouterBaseUrl.value,
          openRouterApiKey.value,
        );
        availableOpenRouterModels.assignAll(models);
        return models;
      }
    } finally {
      isFetchingModels.value = false;
    }
  }

  Future<List<String>> _fetchOllamaModels(String baseUrl) async {
    final clean = _normalizeUrl(baseUrl);
    try {
      final response = await _dio.get(
        '$clean/api/tags',
        options: Options(responseType: ResponseType.json),
      );
      if (response.statusCode == 200 && response.data is Map) {
        final rawModels = response.data['models'];
        if (rawModels is List) {
          return rawModels
              .map((item) {
                if (item is Map && item['name'] != null) {
                  return item['name'].toString();
                }
                return '';
              })
              .where((name) => name.isNotEmpty)
              .toList();
        }
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        rethrow;
      }
      // If 404, check OpenAI-compatible /v1/models
      if (e.response?.statusCode == 404) {
        try {
          final altResponse = await _dio.get(
            '$clean/v1/models',
            options: Options(responseType: ResponseType.json),
          );
          if (altResponse.statusCode == 200 && altResponse.data is Map) {
            final data = altResponse.data['data'];
            if (data is List) {
              return data
                  .map(
                    (item) => (item is Map && item['id'] != null)
                        ? item['id'].toString()
                        : '',
                  )
                  .where((name) => name.isNotEmpty)
                  .toList();
            }
          }
        } catch (_) {
          rethrow;
        }
      } else {
        rethrow;
      }
    }
    return <String>[];
  }

  Future<List<String>> _fetchOpenRouterModels(
    String baseUrl,
    String apiKey,
  ) async {
    final clean = _normalizeUrl(baseUrl);
    final normalized = clean.endsWith('/v1') ? clean : '$clean/v1';
    try {
      final response = await _dio.get(
        '$normalized/models',
        options: Options(
          headers: {
            'Authorization': 'Bearer $apiKey',
            'HTTP-Referer': 'https://dutalk.app',
            'X-Title': 'DuTalk',
          },
          responseType: ResponseType.json,
        ),
      );

      if (response.statusCode == 200 && response.data is Map) {
        final data = response.data['data'];
        if (data is List) {
          final list = data
              .map(
                (item) => (item is Map && item['id'] != null)
                    ? item['id'].toString()
                    : '',
              )
              .where((name) => name.isNotEmpty)
              .toList();
          availableOpenRouterModels.assignAll(list);
          return list;
        }
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 429 &&
          availableOpenRouterModels.isNotEmpty) {
        debugPrint(
          '[AiService] OpenRouter /models returned 429, using recently cached models.',
        );
        return availableOpenRouterModels.toList();
      }
      rethrow;
    }
    return <String>[];
  }

  /// Public accessor to fetch Ollama models from baseUrl via GET /api/tags
  Future<List<String>> fetchOllamaTags(String baseUrl) async {
    final clean = _normalizeUrl(baseUrl);
    return await _fetchOllamaModels(clean);
  }

  /// Public accessor to validate OpenRouter API key via GET /auth/key
  Future<Map<String, dynamic>?> validateOpenRouterKey(
    String apiKey, {
    String? baseUrl,
  }) async {
    final clean = _normalizeUrl(baseUrl ?? openRouterBaseUrl.value);
    final normalized = clean.endsWith('/v1') ? clean : '$clean/v1';

    final response = await _dio.get(
      '$normalized/auth/key',
      options: Options(
        headers: {
          'Authorization': 'Bearer $apiKey',
          'HTTP-Referer': 'https://dutalk.app',
          'X-Title': 'DuTalk',
        },
        responseType: ResponseType.json,
      ),
    );

    if (response.statusCode == 200 && response.data is Map) {
      final data = response.data['data'];
      if (data is Map<String, dynamic>) {
        return data;
      }
      return Map<String, dynamic>.from(response.data as Map);
    }
    return null;
  }

  /// Public accessor to fetch OpenRouter models via GET /models
  Future<List<String>> fetchOpenRouterModelsList(
    String apiKey, {
    String? baseUrl,
  }) async {
    final clean = _normalizeUrl(baseUrl ?? openRouterBaseUrl.value);
    return await _fetchOpenRouterModels(clean, apiKey);
  }

  /// Detects whether Ollama is installed on the user's PC and if its service is active.
  Future<OllamaInstallationStatus> checkOllamaInstallation(
    String baseUrl,
  ) async {
    bool isServiceRunning = false;
    String? version;
    String? binaryPath;
    final cleanUrl = _normalizeUrl(baseUrl);

    // 1. Check if the service is reachable at baseUrl/api/version
    try {
      final response = await _dio.get(
        '$cleanUrl/api/version',
        options: Options(
          responseType: ResponseType.json,
          sendTimeout: const Duration(seconds: 2),
          receiveTimeout: const Duration(seconds: 3),
        ),
      );
      if (response.statusCode == 200 && response.data is Map) {
        isServiceRunning = true;
        version = response.data['version']?.toString();
      }
    } catch (_) {}

    // 2. Check for binary path on Windows/macOS/Linux
    if (!kIsWeb) {
      if (Platform.isWindows) {
        try {
          final res = await Process.run('where.exe', ['ollama']);
          if (res.exitCode == 0 && res.stdout.toString().trim().isNotEmpty) {
            binaryPath = res.stdout
                .toString()
                .trim()
                .split(RegExp(r'[\r\n]+'))
                .first;
          }
        } catch (_) {}

        if (binaryPath == null) {
          final localAppData = Platform.environment['LOCALAPPDATA'];
          if (localAppData != null) {
            final defaultPath = p.join(
              localAppData,
              'Programs',
              'Ollama',
              'ollama.exe',
            );
            if (File(defaultPath).existsSync()) {
              binaryPath = defaultPath;
            }
          }
        }

        if (version == null && binaryPath != null) {
          try {
            final vRes = await Process.run(binaryPath, ['--version']);
            if (vRes.exitCode == 0) {
              version = vRes.stdout.toString().trim().replaceFirst(
                'ollama version is ',
                '',
              );
            }
          } catch (_) {}
        }
      } else {
        try {
          final res = await Process.run('which', ['ollama']);
          if (res.exitCode == 0 && res.stdout.toString().trim().isNotEmpty) {
            binaryPath = res.stdout.toString().trim();
          }
        } catch (_) {}
      }
    }

    final isInstalled = binaryPath != null || isServiceRunning;

    return OllamaInstallationStatus(
      isInstalled: isInstalled,
      version: version,
      binaryPath: binaryPath,
      isServiceRunning: isServiceRunning,
    );
  }

  /// Attempts to launch the Ollama background service if stopped.
  Future<bool> startOllamaService({String? binaryPath}) async {
    if (!kIsWeb && Platform.isWindows) {
      try {
        final exe = binaryPath ?? 'ollama';
        await Process.start(exe, ['serve'], mode: ProcessStartMode.detached);
        return true;
      } catch (e) {
        debugPrint('[AiService] Error starting Ollama: $e');
        return false;
      }
    }
    return false;
  }

  /// Downloads (pulls) an Ollama model with streaming progress updates.
  Future<void> pullOllamaModel(
    String modelName, {
    required void Function(double progress, String status) onProgress,
    String? baseUrl,
    CancelToken? cancelToken,
  }) async {
    final cleanUrl = _normalizeUrl(baseUrl ?? ollamaBaseUrl.value);

    final response = await _dio.post<ResponseBody>(
      '$cleanUrl/api/pull',
      data: jsonEncode({'name': modelName, 'stream': true}),
      options: Options(responseType: ResponseType.stream),
      cancelToken: cancelToken,
    );

    final stream = response.data?.stream;
    if (stream == null) {
      throw const AiException('Failed to open pull stream from Ollama.');
    }

    await for (final chunk
        in stream
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      final line = chunk.trim();
      if (line.isEmpty) continue;
      try {
        final json = jsonDecode(line);
        if (json is Map) {
          final status = json['status']?.toString() ?? 'downloading';
          final total = json['total'] as num?;
          final completed = json['completed'] as num?;
          double prog = 0.0;
          if (total != null && total > 0 && completed != null) {
            prog = (completed / total).clamp(0.0, 1.0);
          } else if (status.contains('success')) {
            prog = 1.0;
          }
          onProgress(prog, status);
        }
      } catch (_) {}
    }
  }

  /// Fetches detailed Ollama models including byte size and parameter size.
  Future<List<OllamaModelDetails>> fetchOllamaModelsDetailed(
    String baseUrl,
  ) async {
    final clean = _normalizeUrl(baseUrl);

    try {
      final response = await _dio.get(
        '$clean/api/tags',
        options: Options(responseType: ResponseType.json),
      );

      if (response.statusCode == 200 && response.data is Map) {
        final raw = response.data['models'];
        if (raw is List) {
          return raw
              .map((item) {
                if (item is Map) {
                  final name = item['name']?.toString() ?? '';
                  final size = item['size'] as int?;
                  final details = item['details'] as Map?;
                  final paramSize = details?['parameter_size']?.toString();
                  final family = details?['family']?.toString();
                  final quant = details?['quantization_level']?.toString();
                  DateTime? modAt;
                  if (item['modified_at'] != null) {
                    modAt = DateTime.tryParse(item['modified_at'].toString());
                  }

                  return OllamaModelDetails(
                    name: name,
                    sizeBytes: size,
                    parameterSize: paramSize,
                    family: family,
                    quantizationLevel: quant,
                    modifiedAt: modAt,
                  );
                }
                return OllamaModelDetails(name: item.toString());
              })
              .where((m) => m.name.isNotEmpty)
              .toList();
        }
      }
    } catch (_) {}

    return [];
  }

  /// Fetches detailed OpenRouter models including pricing and context length.
  Future<List<OpenRouterModelDetails>> fetchOpenRouterModelsDetailed(
    String apiKey, {
    String? baseUrl,
  }) async {
    final clean = _normalizeUrl(baseUrl ?? openRouterBaseUrl.value);
    final normalized = clean.endsWith('/v1') ? clean : '$clean/v1';

    try {
      final response = await _dio.get(
        '$normalized/models',
        options: Options(
          headers: {
            'Authorization': 'Bearer $apiKey',
            'HTTP-Referer': 'https://dutalk.app',
            'X-Title': 'DuTalk',
          },
          responseType: ResponseType.json,
        ),
      );

      if (response.statusCode == 200 && response.data is Map) {
        final raw = response.data['data'];
        if (raw is List) {
          return raw
              .map((item) {
                if (item is Map) {
                  final id = item['id']?.toString() ?? '';
                  final name = item['name']?.toString() ?? id;
                  final ctx = item['context_length'] as int?;
                  final pricing = item['pricing'] as Map?;
                  final promptPrice = double.tryParse(
                    pricing?['prompt']?.toString() ?? '',
                  );
                  final complPrice = double.tryParse(
                    pricing?['completion']?.toString() ?? '',
                  );
                  final desc = item['description']?.toString();

                  return OpenRouterModelDetails(
                    id: id,
                    name: name,
                    contextLength: ctx,
                    promptPrice: promptPrice,
                    completionPrice: complPrice,
                    description: desc,
                  );
                }
                return OpenRouterModelDetails(
                  id: item.toString(),
                  name: item.toString(),
                );
              })
              .where((m) => m.id.isNotEmpty)
              .toList();
        }
      }
    } catch (_) {}

    return [];
  }

  /// Builds the ordered OpenRouter model fallback list.
  /// For `:free` models, a 429 or transient error rotates through [PromptTemplates.openRouterFreeFallbacks].
  @visibleForTesting
  List<String> buildOpenRouterCandidateModels(String primaryModel) {
    final trimmed = primaryModel.trim();
    final candidates = <String>[];
    if (trimmed.isNotEmpty) {
      candidates.add(trimmed);
    }
    if (trimmed.isEmpty || trimmed.contains(':free')) {
      for (final fallback in PromptTemplates.openRouterFreeFallbacks) {
        if (!candidates.contains(fallback)) {
          candidates.add(fallback);
        }
      }
      for (final rec in AiProvider.openRouter.recommendedModels) {
        if (rec.contains(':free') && !candidates.contains(rec)) {
          candidates.add(rec);
        }
      }
    }
    return candidates;
  }

  /// Executes a real lightweight inference test with the chosen model.
  Future<ModelInferenceTestResult> testModelInference({
    required AiProvider provider,
    required String model,
    String? baseUrl,
    String? apiKey,
  }) async {
    final cleanModel = model.trim();
    if (cleanModel.isEmpty) {
      return ModelInferenceTestResult.failure(
        'Model name cannot be empty for inference test.',
      );
    }

    final stopwatch = Stopwatch()..start();
    const testPrompt = PromptTemplates.connectionTestPrompt;

    try {
      final cleanUrl = _normalizeUrl(
        baseUrl ??
            (provider == AiProvider.ollama
                ? ollamaBaseUrl.value
                : openRouterBaseUrl.value),
      );
      final key =
          apiKey ??
          (provider == AiProvider.ollama
              ? ollamaApiKey.value
              : openRouterApiKey.value);

      String responseText = '';

      if (provider == AiProvider.ollama) {
        final body = {
          'model': cleanModel,
          'messages': [
            {'role': 'user', 'content': testPrompt},
          ],
          'stream': false,
          'keep_alive': PromptTemplates.ollamaKeepAlive,
          'options': {
            'num_predict': 30,
            'num_ctx': PromptTemplates.ollamaNumCtx,
            'temperature': 0.1,
          },
        };
        final res = await _dio.post(
          '$cleanUrl/api/chat',
          data: jsonEncode(body),
          options: Options(
            sendTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 35),
          ),
        );
        if (res.statusCode == 200 && res.data is Map) {
          responseText = res.data['message']?['content']?.toString() ?? '';
        }
      } else {
        if (key.trim().isEmpty) {
          throw const AiException(
            'OpenRouter API key is required to test inference.',
            statusCode: 401,
            provider: AiProvider.openRouter,
          );
        }

        final normalized = cleanUrl.endsWith('/v1') ? cleanUrl : '$cleanUrl/v1';
        final candidates = buildOpenRouterCandidateModels(cleanModel);
        final totalAttempts = candidates.length > 1 ? candidates.length : 3;

        for (var attempt = 0; attempt < totalAttempts; attempt++) {
          final modelForAttempt = candidates.length > 1
              ? candidates[attempt]
              : candidates.first;
          try {
            final res = await _dio.post(
              '$normalized/chat/completions',
              data: jsonEncode({
                'model': modelForAttempt,
                'messages': [
                  {'role': 'user', 'content': testPrompt},
                ],
                'max_tokens': 30,
                'temperature': 0.1,
              }),
              options: Options(
                headers: {
                  'Authorization': 'Bearer $key',
                  'HTTP-Referer': 'https://dutalk.app',
                  'X-Title': 'DuTalk',
                  'Content-Type': 'application/json',
                },
                sendTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 35),
              ),
            );
            if (res.statusCode == 200 && res.data is Map) {
              final choices = res.data['choices'];
              if (choices is List && choices.isNotEmpty) {
                responseText =
                    choices[0]['message']?['content']?.toString() ?? '';
                break;
              }
            }
          } on DioException catch (e) {
            final code = e.response?.statusCode;
            final canFailover = candidates.length > 1 &&
                (code == 429 || code == 404 || code == 502 || code == 503 || code == 504);
            final isRetryable = code == 429 || code == 502 || code == 503;
            if ((canFailover || isRetryable) && attempt < totalAttempts - 1) {
              await Future.delayed(
                Duration(milliseconds: _isTestEnv ? 10 : 800 * (attempt + 1)),
              );
              continue;
            }
            rethrow;
          }
        }
      }
      stopwatch.stop();

      final cleaned = TextSanitizer.sanitize(
        responseText,
        enforceSentenceLimit: false,
      );
      if (cleaned.isEmpty) {
        return ModelInferenceTestResult.failure(
          'Model "$cleanModel" returned an empty response. It might still be loading into memory.',
        );
      }

      return ModelInferenceTestResult.success(
        responseText: cleaned,
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    } on DioException catch (e) {
      stopwatch.stop();
      final msg = _formatDioError(e, provider, baseUrl ?? '');
      return ModelInferenceTestResult.failure(msg);
    } catch (e) {
      stopwatch.stop();
      return ModelInferenceTestResult.failure('Inference test failed: $e');
    }
  }

  // --- Core Chat Generation ---

  Future<String> sendChatMessage({
    required List<Map<String, String>> messages,
    String? systemPrompt,
    double? temperature,
    int? maxTokens,
    List<String>? stop,
    bool sanitizeOutput = true,
    bool enforceSentenceLimit = true,
  }) async {
    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter is not configured. Please enter your API key in Settings.',
        provider: activeProvider.value,
      );
    }

    if (messages.isEmpty) {
      throw const AiException(
        'No conversation messages provided for AI generation.',
      );
    }

    final model = currentModel.trim();
    if (model.isEmpty) {
      throw const AiException(
        'No AI model selected. Please select a model in Settings.',
      );
    }

    isGenerating.value = true;
    lastErrorMessage.value = null;

    try {
      final formattedMessages = _prependSystemPrompt(messages, systemPrompt);
      var rawResult = await _dispatchChatRequest(
        formattedMessages,
        temperature: temperature,
        maxTokens: maxTokens,
        stop: stop,
      );

      // Silent single retry if the model emitted unresolved template placeholders
      if (sanitizeOutput && TextSanitizer.hasPlaceholderPattern(rawResult)) {
        debugPrint(
          '[AiService] Detected placeholder pattern in raw response; retrying once silently.',
        );
        try {
          final retryMessages = <Map<String, String>>[
            ...formattedMessages,
            {'role': 'assistant', 'content': rawResult},
            {
              'role': 'user',
              'content': PromptTemplates.placeholderRetryInstruction,
            },
          ];
          final retriedRaw = await _dispatchChatRequest(
            retryMessages,
            temperature: temperature,
            maxTokens: maxTokens,
            stop: stop,
          );
          if (retriedRaw.trim().isNotEmpty) {
            rawResult = retriedRaw;
          }
        } catch (e) {
          debugPrint('[AiService] Placeholder retry note: $e');
        }
      }

      final cleaned = sanitizeOutput
          ? TextSanitizer.sanitize(
              rawResult,
              enforceSentenceLimit: enforceSentenceLimit,
            )
          : _cleanResponseText(rawResult);
      if (cleaned.isEmpty) {
        throw AiException('AI model "$model" returned an empty response.');
      }
      return cleaned;
    } on DioException catch (e) {
      final msg = await _formatDioErrorAsync(e, activeProvider.value, currentBaseUrl);
      lastErrorMessage.value = msg;
      throw AiException(
        msg,
        statusCode: e.response?.statusCode,
        provider: activeProvider.value,
      );
    } on AiException catch (e) {
      lastErrorMessage.value = e.message;
      rethrow;
    } catch (e) {
      final msg = 'AI Request failed: $e';
      lastErrorMessage.value = msg;
      throw AiException(msg, provider: activeProvider.value);
    } finally {
      isGenerating.value = false;
    }
  }

  /// Streams raw AI text deltas from Ollama or OpenRouter.
  Stream<String> streamChatMessage({
    required List<Map<String, String>> messages,
    String? systemPrompt,
    double? temperature,
    int? maxTokens,
    List<String>? stop,
  }) async* {
    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter is not configured. Please enter your API key in Settings.',
        provider: activeProvider.value,
      );
    }
    if (messages.isEmpty) {
      throw const AiException(
        'No conversation messages provided for AI generation.',
      );
    }
    final model = currentModel.trim();
    if (model.isEmpty) {
      throw const AiException(
        'No AI model selected. Please select a model in Settings.',
      );
    }

    isGenerating.value = true;
    lastErrorMessage.value = null;

    try {
      final formattedMessages = _prependSystemPrompt(messages, systemPrompt);
      final sourceStream = activeProvider.value == AiProvider.ollama
          ? _streamOllamaChat(
              formattedMessages,
              temperature: temperature,
              maxTokens: maxTokens,
              stop: stop,
            )
          : _streamOpenRouterChat(
              formattedMessages,
              temperature: temperature,
              maxTokens: maxTokens,
              stop: stop,
            );
      await for (final chunk in sourceStream) {
        yield chunk;
      }
    } on DioException catch (e) {
      final msg = await _formatDioErrorAsync(e, activeProvider.value, currentBaseUrl);
      lastErrorMessage.value = msg;
      throw AiException(
        msg,
        statusCode: e.response?.statusCode,
        provider: activeProvider.value,
      );
    } on AiException catch (e) {
      lastErrorMessage.value = e.message;
      rethrow;
    } catch (e) {
      final msg = 'AI Stream failed: $e';
      lastErrorMessage.value = msg;
      throw AiException(msg, provider: activeProvider.value);
    } finally {
      isGenerating.value = false;
    }
  }

  List<Map<String, String>> _prependSystemPrompt(
    List<Map<String, String>> messages,
    String? systemPrompt,
  ) {
    final formatted = <Map<String, String>>[];
    if (systemPrompt != null && systemPrompt.trim().isNotEmpty) {
      formatted.add({'role': 'system', 'content': systemPrompt.trim()});
    }
    formatted.addAll(messages);
    return formatted;
  }

  Future<String> _dispatchChatRequest(
    List<Map<String, String>> formattedMessages, {
    double? temperature,
    int? maxTokens,
    List<String>? stop,
  }) {
    if (activeProvider.value == AiProvider.ollama) {
      return _sendOllamaChat(
        formattedMessages,
        temperature: temperature,
        maxTokens: maxTokens,
        stop: stop,
      );
    }
    return _sendOpenRouterChat(
      formattedMessages,
      temperature: temperature,
      maxTokens: maxTokens,
      stop: stop,
    );
  }

  Future<String> _sendOllamaChat(
    List<Map<String, String>> messages, {
    double? temperature,
    int? maxTokens,
    List<String>? stop,
  }) async {
    final baseUrl = _normalizeUrl(ollamaBaseUrl.value);
    final model = ollamaModel.value.trim();

    if (baseUrl.isEmpty) {
      throw const AiException(
        'Ollama Base URL is not configured. Please set the Base URL in Settings.',
        provider: AiProvider.ollama,
      );
    }
    if (model.isEmpty) {
      throw const AiException(
        'Ollama model is not selected. Please select an installed model in Settings.',
        provider: AiProvider.ollama,
      );
    }

    final effectiveMaxTokens =
        maxTokens ?? PromptTemplates.conversationMaxTokens;
    final effectiveTemp =
        temperature ?? PromptTemplates.conversationTemperature;

    final body = {
      'model': model,
      'messages': messages,
      'stream': false,
      'keep_alive': PromptTemplates.ollamaKeepAlive,
      'options': {
        'temperature': effectiveTemp,
        'num_predict': effectiveMaxTokens,
        'num_ctx': PromptTemplates.ollamaNumCtx,
        if (stop != null && stop.isNotEmpty) 'stop': stop,
      },
    };

    final headers = <String, dynamic>{
      'Content-Type': 'application/json',
      if (ollamaApiKey.value.isNotEmpty)
        'Authorization': 'Bearer ${ollamaApiKey.value}',
    };

    try {
      final response = await _dio.post(
        '$baseUrl/api/chat',
        data: jsonEncode(body),
        options: Options(headers: headers),
      );

      if (response.statusCode == 200 && response.data is Map) {
        final message = response.data['message'];
        if (message is Map && message['content'] != null) {
          return _cleanResponseText(message['content'].toString());
        }
      }
    } on DioException catch (e) {
      // If /api/chat is 404, attempt OpenAI-compatible endpoint /v1/chat/completions
      if (e.response?.statusCode == 404) {
        final altResponse = await _dio.post(
          '$baseUrl/v1/chat/completions',
          data: jsonEncode({
            'model': model,
            'messages': messages,
            'temperature': effectiveTemp,
            'max_tokens': effectiveMaxTokens,
            if (stop != null && stop.isNotEmpty) 'stop': stop,
          }),
          options: Options(headers: headers),
        );
        if (altResponse.statusCode == 200 && altResponse.data is Map) {
          final choices = altResponse.data['choices'];
          if (choices is List && choices.isNotEmpty) {
            final content = choices[0]['message']?['content'];
            if (content != null) return _cleanResponseText(content.toString());
          }
        }
      }
      rethrow;
    }

    throw const AiException('Invalid response structure received from Ollama.');
  }

  Stream<String> _streamOllamaChat(
    List<Map<String, String>> messages, {
    double? temperature,
    int? maxTokens,
    List<String>? stop,
  }) async* {
    final baseUrl = _normalizeUrl(ollamaBaseUrl.value);
    final model = ollamaModel.value.trim();

    if (baseUrl.isEmpty) {
      throw const AiException(
        'Ollama Base URL is not configured. Please set the Base URL in Settings.',
        provider: AiProvider.ollama,
      );
    }
    if (model.isEmpty) {
      throw const AiException(
        'Ollama model is not selected. Please select an installed model in Settings.',
        provider: AiProvider.ollama,
      );
    }

    final effectiveMaxTokens =
        maxTokens ?? PromptTemplates.conversationMaxTokens;
    final effectiveTemp =
        temperature ?? PromptTemplates.conversationTemperature;

    final headers = <String, dynamic>{
      'Content-Type': 'application/json',
      if (ollamaApiKey.value.isNotEmpty)
        'Authorization': 'Bearer ${ollamaApiKey.value}',
    };

    final body = {
      'model': model,
      'messages': messages,
      'stream': true,
      'keep_alive': PromptTemplates.ollamaKeepAlive,
      'options': {
        'temperature': effectiveTemp,
        'num_predict': effectiveMaxTokens,
        'num_ctx': PromptTemplates.ollamaNumCtx,
        if (stop != null && stop.isNotEmpty) 'stop': stop,
      },
    };

    try {
      final response = await _dio.post<ResponseBody>(
        '$baseUrl/api/chat',
        data: jsonEncode(body),
        options: Options(headers: headers, responseType: ResponseType.stream),
      );

      final stream = response.data?.stream;
      if (stream == null) {
        throw const AiException('Failed to open stream from Ollama.');
      }

      await for (final delta in _parseNdjsonOrSseStream(stream)) {
        if (delta.isNotEmpty) yield delta;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        final altResponse = await _dio.post<ResponseBody>(
          '$baseUrl/v1/chat/completions',
          data: jsonEncode({
            'model': model,
            'messages': messages,
            'stream': true,
            'temperature': effectiveTemp,
            'max_tokens': effectiveMaxTokens,
            if (stop != null && stop.isNotEmpty) 'stop': stop,
          }),
          options: Options(headers: headers, responseType: ResponseType.stream),
        );
        final altStream = altResponse.data?.stream;
        if (altStream != null) {
          await for (final delta in _parseNdjsonOrSseStream(altStream)) {
            if (delta.isNotEmpty) yield delta;
          }
          return;
        }
      }
      rethrow;
    }
  }

  List<String> _buildOpenRouterAttemptModels(String primaryModel) {
    final candidates = buildOpenRouterCandidateModels(primaryModel);
    if (candidates.length > 1) {
      // Give the final router fallback ('openrouter/free') one extra retry
      // since each call can route to a different upstream provider.
      return [...candidates, candidates.last];
    }
    return [candidates.first, candidates.first, candidates.first];
  }

  bool _isRetryableOpenRouterDioError(
    DioException e, {
    required bool hasFallbackModels,
  }) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return true;
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode;
        if (status == 408 ||
            status == 429 ||
            status == 500 ||
            status == 502 ||
            status == 503 ||
            status == 504) {
          return true;
        }
        return hasFallbackModels && status == 404;
      case DioExceptionType.badCertificate:
      case DioExceptionType.cancel:
        return false;
      default:
        return true;
    }
  }

  int _openRouterBackoffMs(int attempt, {String? retryAfterHeader}) {
    if (_isTestEnv) return 10;
    if (retryAfterHeader != null) {
      final seconds = int.tryParse(retryAfterHeader.trim());
      if (seconds != null && seconds > 0 && seconds <= 8) {
        return seconds * 1000;
      }
    }
    final shift = math.min(attempt, 4);
    return math.min(6000, 400 * (1 << shift));
  }

  String _extractOpenRouterContent(dynamic rawContent) {
    if (rawContent == null) return '';
    if (rawContent is String) return rawContent;
    if (rawContent is List) {
      final buf = StringBuffer();
      for (final part in rawContent) {
        if (part is Map) {
          final text = part['text'] ?? part['content'];
          if (text != null) buf.write(text.toString());
        } else if (part is String) {
          buf.write(part);
        }
      }
      return buf.toString();
    }
    return rawContent.toString();
  }

  Future<String> _sendOpenRouterChat(
    List<Map<String, String>> messages, {
    double? temperature,
    int? maxTokens,
    List<String>? stop,
  }) async {
    final baseUrl = openRouterBaseUrl.value;
    final primaryModel = openRouterModel.value.trim();
    final key = openRouterApiKey.value.trim();

    if (primaryModel.isEmpty) {
      throw const AiException(
        'OpenRouter model is not selected. Please select a model in Settings.',
        provider: AiProvider.openRouter,
      );
    }

    if (key.isEmpty) {
      throw const AiException(
        'OpenRouter API key is missing. Please enter your API key in Settings.',
        statusCode: 401,
        provider: AiProvider.openRouter,
      );
    }

    final clean = _normalizeUrl(baseUrl);
    final normalizedBase = clean.endsWith('/v1') ? clean : '$clean/v1';
    final normalizedUrl = '$normalizedBase/chat/completions';

    DioException? lastDioError;

    final candidateModels = buildOpenRouterCandidateModels(primaryModel);
    final attemptModels = _buildOpenRouterAttemptModels(primaryModel);

    lastDioError = null;

    for (var attempt = 0; attempt < attemptModels.length; attempt++) {
      final activeModel = attemptModels[attempt];

      final effectiveMaxTokens = math.max(
        maxTokens ?? PromptTemplates.conversationMaxTokens,
        1024,
      );
      final orStop = stop?.where((s) => s != '\n\n').toList();
      final body = {
        'model': activeModel,
        'messages': messages,
        'temperature': temperature ?? PromptTemplates.conversationTemperature,
        'max_tokens': effectiveMaxTokens,
        if (orStop != null && orStop.isNotEmpty) 'stop': orStop,
      };

      try {
        final response = await _dio.post(
          normalizedUrl,
          data: jsonEncode(body),
          options: Options(
            headers: {
              'Authorization': 'Bearer $key',
              'HTTP-Referer': 'https://dutalk.app',
              'X-Title': 'DuTalk Interview Coach',
              'Content-Type': 'application/json',
            },
          ),
        );

        if (response.statusCode == 200 && response.data is Map) {
          final choices = response.data['choices'];
          if (choices is List && choices.isNotEmpty && choices[0] is Map) {
            final choice = choices[0] as Map;
            final msg = choice['message'];
            final rawContent = msg is Map
                ? _extractOpenRouterContent(msg['content'])
                : (choice['text']?.toString() ?? '');
            final cleaned = _cleanResponseText(rawContent);
            if (cleaned.isNotEmpty) {
              return cleaned;
            }
          }
        }
        if (attempt < attemptModels.length - 1) {
          final delayMs = _openRouterBackoffMs(attempt);
          debugPrint(
            '[AiService] OpenRouter returned empty content on "$activeModel" (attempt $attempt); retrying in ${delayMs}ms.',
          );
          await Future.delayed(Duration(milliseconds: delayMs));
          continue;
        }
        throw AiException(
          'OpenRouter returned an empty response for "$activeModel". Please retry or select another model in Settings.',
          provider: AiProvider.openRouter,
        );
      } on DioException catch (e) {
        lastDioError = e;
        final isRetryable = _isRetryableOpenRouterDioError(
          e,
          hasFallbackModels: candidateModels.length > 1,
        );

        if (isRetryable && attempt < attemptModels.length - 1) {
          final delayMs = _openRouterBackoffMs(
            attempt,
            retryAfterHeader: candidateModels.length == 1
                ? e.response?.headers.value('retry-after')
                : null,
          );
          debugPrint(
            '[AiService] OpenRouter error (${e.type}, status ${e.response?.statusCode}) on "$activeModel" (attempt $attempt); retrying in ${delayMs}ms.',
          );
          await Future.delayed(Duration(milliseconds: delayMs));
          continue;
        }
        rethrow;
      }
    }

    if (lastDioError != null) throw lastDioError;
    throw const AiException('OpenRouter request failed after retries.');
  }

  Stream<String> _streamOpenRouterChat(
    List<Map<String, String>> messages, {
    double? temperature,
    int? maxTokens,
    List<String>? stop,
  }) async* {
    final baseUrl = openRouterBaseUrl.value;
    final primaryModel = openRouterModel.value.trim();
    final key = openRouterApiKey.value.trim();

    if (primaryModel.isEmpty) {
      throw const AiException(
        'OpenRouter model is not selected. Please select a model in Settings.',
        provider: AiProvider.openRouter,
      );
    }
    if (key.isEmpty) {
      throw const AiException(
        'OpenRouter API key is missing. Please enter your API key in Settings.',
        statusCode: 401,
        provider: AiProvider.openRouter,
      );
    }

    final clean = _normalizeUrl(baseUrl);
    final normalizedBase = clean.endsWith('/v1') ? clean : '$clean/v1';
    final normalizedUrl = '$normalizedBase/chat/completions';

    final candidateModels = buildOpenRouterCandidateModels(primaryModel);
    final attemptModels = _buildOpenRouterAttemptModels(primaryModel);

    DioException? lastStreamDioError;
    for (var attempt = 0; attempt < attemptModels.length; attempt++) {
      final activeModel = attemptModels[attempt];

      final effectiveMaxTokens = math.max(
        maxTokens ?? PromptTemplates.conversationMaxTokens,
        1024,
      );
      final orStop = stop?.where((s) => s != '\n\n').toList();
      final body = {
        'model': activeModel,
        'messages': messages,
        'stream': true,
        'temperature': temperature ?? PromptTemplates.conversationTemperature,
        'max_tokens': effectiveMaxTokens,
        if (orStop != null && orStop.isNotEmpty) 'stop': orStop,
      };

      try {
        final response = await _dio.post<ResponseBody>(
          normalizedUrl,
          data: jsonEncode(body),
          options: Options(
            headers: {
              'Authorization': 'Bearer $key',
              'HTTP-Referer': 'https://dutalk.app',
              'X-Title': 'DuTalk Interview Coach',
              'Content-Type': 'application/json',
            },
            responseType: ResponseType.stream,
          ),
        );

        final stream = response.data?.stream;
        if (stream == null) {
          throw const AiException(
            'Failed to open stream from OpenRouter.',
            provider: AiProvider.openRouter,
          );
        }

        var hasNonWhitespaceToken = false;
        final leadingBuffer = StringBuffer();
        await for (final delta in _parseNdjsonOrSseStream(stream)) {
          if (delta.isEmpty) continue;
          if (!hasNonWhitespaceToken) {
            leadingBuffer.write(delta);
            if (delta.trim().isNotEmpty) {
              hasNonWhitespaceToken = true;
              yield leadingBuffer.toString();
              leadingBuffer.clear();
            }
          } else {
            yield delta;
          }
        }
        if (hasNonWhitespaceToken) {
          return;
        }

        if (attempt < attemptModels.length - 1) {
          final delayMs = _openRouterBackoffMs(attempt);
          debugPrint(
            '[AiService] OpenRouter stream emitted empty content on "$activeModel" (attempt $attempt); retrying in ${delayMs}ms.',
          );
          await Future.delayed(Duration(milliseconds: delayMs));
          continue;
        }

        // Final safeguard: try non-streaming chat completion once before failing
        debugPrint(
          '[AiService] OpenRouter streaming attempts exhausted with empty content; trying non-streaming fallback.',
        );
        final fallbackReply = await _sendOpenRouterChat(
          messages,
          temperature: temperature,
          maxTokens: effectiveMaxTokens,
          stop: stop,
        );
        if (fallbackReply.trim().isNotEmpty) {
          yield fallbackReply;
          return;
        }

        throw AiException(
          'OpenRouter returned an empty response for "$activeModel". Please retry or select another model in Settings.',
          provider: AiProvider.openRouter,
        );
      } on DioException catch (e) {
        lastStreamDioError = e;
        final isRetryable = _isRetryableOpenRouterDioError(
          e,
          hasFallbackModels: candidateModels.length > 1,
        );

        if (isRetryable && attempt < attemptModels.length - 1) {
          final delayMs = _openRouterBackoffMs(
            attempt,
            retryAfterHeader: candidateModels.length == 1
                ? e.response?.headers.value('retry-after')
                : null,
          );
          debugPrint(
            '[AiService] OpenRouter stream error (${e.type}, status ${e.response?.statusCode}) on "$activeModel" (attempt $attempt); retrying in ${delayMs}ms.',
          );
          await Future.delayed(Duration(milliseconds: delayMs));
          continue;
        }
        rethrow;
      }
    }

    if (lastStreamDioError != null) throw lastStreamDioError;
    throw const AiException('OpenRouter stream failed after retries.');
  }

  /// Parses both Ollama NDJSON chunks and OpenAI/OpenRouter SSE lines, as well
  /// as single-JSON non-streaming responses (for test adapters or fallback endpoints).
  Stream<String> _parseNdjsonOrSseStream(Stream<List<int>> byteStream) async* {
    await for (final rawLine in byteStream
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      String payload = line;
      if (payload.startsWith('data:')) {
        payload = payload.substring(5).trim();
      }
      if (payload.isEmpty) continue;
      if (payload == '[DONE]') {
        return;
      }

      try {
        final decoded = jsonDecode(payload);
        if (decoded is Map) {
          if (decoded['error'] != null) {
            final err = decoded['error'];
            final errMsg = err is Map
                ? (err['message']?.toString() ?? err.toString())
                : err.toString();
            throw AiException(
              errMsg.isNotEmpty ? errMsg : 'AI stream error received.',
              provider: activeProvider.value,
            );
          }
          final isOllamaDone = decoded['done'] == true;
          // Ollama /api/chat chunk
          final msg = decoded['message'];
          if (msg is Map && msg['content'] != null) {
            final content = msg['content'].toString();
            if (content.isNotEmpty) yield content;
            if (isOllamaDone) return;
            continue;
          }
          // Ollama /api/generate style
          if (decoded['response'] != null) {
            final resp = decoded['response'].toString();
            if (resp.isNotEmpty) yield resp;
            if (isOllamaDone) return;
            continue;
          }
          if (isOllamaDone) {
            return;
          }
          // OpenAI / OpenRouter SSE delta or non-streamed message
          final choices = decoded['choices'];
          if (choices is List && choices.isNotEmpty && choices[0] is Map) {
            final choice = choices[0] as Map;
            if (choice['error'] != null) {
              final err = choice['error'];
              final errMsg = err is Map
                  ? (err['message']?.toString() ?? err.toString())
                  : err.toString();
              throw AiException(
                errMsg.isNotEmpty ? errMsg : 'AI stream error received.',
                provider: activeProvider.value,
              );
            }
            final delta = choice['delta'];
            if (delta is Map && delta['content'] != null) {
              final content = _extractOpenRouterContent(delta['content']);
              if (content.isNotEmpty) yield content;
              continue;
            }
            final fullMsg = choice['message'];
            if (fullMsg is Map && fullMsg['content'] != null) {
              final content = _extractOpenRouterContent(fullMsg['content']);
              if (content.isNotEmpty) yield content;
              continue;
            }
            if (choice['text'] != null) {
              final content = choice['text'].toString();
              if (content.isNotEmpty) yield content;
              continue;
            }
          }
        }
      } on AiException {
        rethrow;
      } catch (_) {
        // Ignore malformed partial SSE/comment lines (e.g. ': OPENROUTER PROCESSING')
      }
    }
  }

  /// Removes deepseek/r1 reasoning tags (`<think>...</think>`) and trailing whitespace
  String _cleanResponseText(String text) {
    var cleaned = text.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '');
    return cleaned.trim();
  }

  String _extractServerErrorMessageSync(dynamic data) {
    if (data == null) return '';
    dynamic parsed = data;
    if (parsed is String) {
      final trimmed = parsed.trim();
      if (trimmed.isEmpty) return '';
      try {
        parsed = jsonDecode(trimmed);
      } catch (_) {
        return trimmed;
      }
    }
    if (parsed is Map) {
      final err = parsed['error'];
      if (err != null) {
        if (err is Map) {
          final msg = err['message']?.toString().trim() ?? '';
          if (msg.isNotEmpty) return msg;
          final raw = err['metadata']?['raw']?.toString().trim() ?? '';
          if (raw.isNotEmpty) return raw;
        }
        return err.toString().trim();
      }
      final msg = parsed['message']?.toString().trim() ?? '';
      if (msg.isNotEmpty) return msg;
    }
    return '';
  }

  Future<String> _extractServerErrorMessageAsync(dynamic data) async {
    if (data is ResponseBody) {
      try {
        final bytes = <int>[];
        await for (final chunk in data.stream) {
          bytes.addAll(chunk);
          if (bytes.length >= 8192) break;
        }
        final text = const Utf8Decoder(allowMalformed: true).convert(bytes);
        return _extractServerErrorMessageSync(text);
      } catch (_) {
        return '';
      }
    }
    return _extractServerErrorMessageSync(data);
  }

  Future<String> _formatDioErrorAsync(
    DioException e,
    AiProvider provider,
    String baseUrl,
  ) async {
    final serverMsg = e.type == DioExceptionType.badResponse
        ? await _extractServerErrorMessageAsync(e.response?.data)
        : '';
    return _formatDioError(
      e,
      provider,
      baseUrl,
      serverMsgOverride: serverMsg,
    );
  }

  String _formatDioError(
    DioException e,
    AiProvider provider,
    String baseUrl, {
    String? serverMsgOverride,
  }) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Connection timed out while contacting ${provider.displayName}. Please verify network stability or provider latency.';
      case DioExceptionType.connectionError:
        if (provider == AiProvider.ollama) {
          return 'Unable to reach Ollama at $baseUrl. Ensure Ollama is installed and running (`ollama serve`).';
        }
        return 'Network connection error contacting OpenRouter ($baseUrl). Please check your internet connection.';
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode;
        final serverMsg = (serverMsgOverride != null && serverMsgOverride.isNotEmpty)
            ? serverMsgOverride
            : _extractServerErrorMessageSync(e.response?.data);
        final detail = serverMsg.isNotEmpty ? ': $serverMsg' : '';

        if (status == 400) {
          return 'Bad request (400) for ${provider.displayName}$detail.';
        } else if (status == 401) {
          return 'Authentication failed (401) for ${provider.displayName}${serverMsg.isNotEmpty ? ': $serverMsg' : ': Invalid API Key.'}';
        } else if (status == 402) {
          return 'Insufficient credits or payment required (402) for ${provider.displayName}$detail.';
        } else if (status == 403) {
          return 'Access forbidden (403) for ${provider.displayName}$detail.';
        } else if (status == 404) {
          return 'Endpoint or model not found (404) at $baseUrl${serverMsg.isNotEmpty ? ': $serverMsg' : '. Check model name or Base URL.'}';
        } else if (status == 429) {
          return 'Rate limit reached (429) for ${provider.displayName}$detail. Please wait a moment before trying again.';
        }
        return 'Server returned error $status$detail.';
      case DioExceptionType.cancel:
        return 'Request was cancelled.';
      default:
        return 'Request error: ${e.message ?? 'Unknown network failure'}';
    }
  }

  // --- High-level Application Integration ---

  ({
    String systemPrompt,
    List<Map<String, String>> messages,
    List<String> stop,
  }) _buildSessionRequest({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    int totalTarget = 8,
  }) {
    final session = sessionController ??
        (Get.isRegistered<SessionController>()
            ? Get.find<SessionController>()
            : null);

    final candidateName = Get.isRegistered<ProfileController>()
        ? Get.find<ProfileController>().fullName
        : null;

    final isSmallLocal = activeProvider.value == AiProvider.ollama &&
        PromptTemplates.isSmallLocalModel(ollamaModel.value);

    final isEnglish =
        session?.selectedModule.value == PracticeModule.englishConversation;

    final String systemPrompt;
    if (isEnglish) {
      final topic = (session?.isCustomTopic == true &&
              session?.customTopicController.text.trim().isNotEmpty == true)
          ? session!.customTopicController.text.trim()
          : (session?.selectedTopic.value ?? 'Daily Life');

      systemPrompt = PromptTemplates.buildEnglishConversationSystemPrompt(
        topic: topic,
        difficulty:
            session?.englishDifficulty.value ?? DifficultyLevel.intermediate,
        personality: session?.selectedPersonality.value ?? AiPersonality.friendly,
        dialect: session?.selectedDialect.value ?? LanguageDialect.english,
        correctionMode:
            session?.selectedCorrectionMode.value ?? CorrectionMode.importantMistakes,
        conversationStyle:
            session?.selectedConversationStyle.value ?? ConversationStyle.normal,
        responseStyle:
            session?.selectedResponseStyle.value ?? AiResponseStyle.natural,
        candidateName: candidateName,
        includeSmallModelExample: isSmallLocal,
      );
    } else {
      final aiTurnCount = transcriptHistory.where((m) => m.isAi).length;
      final interviewType =
          session?.selectedInterviewType.value ?? InterviewType.technical;
      final techSkills =
          session?.selectedTechnicalSkills.toList() ?? const <String>[];
      final softSkills =
          session?.selectedSoftSkills.toList() ?? const <String>[];

      final flowState = PromptTemplates.computeInterviewFlowState(
        aiTurnCount: aiTurnCount,
        totalTarget: totalTarget,
        interviewType: interviewType,
        technicalSkills: techSkills,
        softSkills: softSkills,
      );

      systemPrompt = PromptTemplates.buildMockInterviewSystemPrompt(
        role: session?.targetJobRole.value ?? 'Software Engineer',
        education: session?.selectedEducation.value,
        interviewType: interviewType,
        targetCompany: session?.targetCompanyController.text.trim(),
        technicalSkills: techSkills,
        softSkills: softSkills,
        difficulty:
            session?.mockDifficulty.value ?? DifficultyLevel.intermediate,
        candidateName: candidateName,
        includeSmallModelExample: isSmallLocal,
        stageDirective: flowState.stageDirective,
      );
    }

    final messages = PromptTemplates.buildConversationMessages(
      transcriptHistory: transcriptHistory,
      currentUserInput: userInput,
    );

    return (
      systemPrompt: systemPrompt,
      messages: messages,
      stop: PromptTemplates.conversationStopSequences,
    );
  }

  /// Generates the next AI response in a mock interview or English practice session.
  Future<String> generateSessionReply({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    String? detectedLanguageCode,
    int totalTarget = 8,
  }) async {
    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter API key is missing. Please enter your API key in Settings.',
        provider: activeProvider.value,
      );
    }

    if (userInput.trim().isEmpty) {
      throw const AiException('User response cannot be empty.');
    }

    final req = _buildSessionRequest(
      userInput: userInput,
      transcriptHistory: transcriptHistory,
      sessionController: sessionController,
      totalTarget: totalTarget,
    );

    return await sendChatMessage(
      messages: req.messages,
      systemPrompt: req.systemPrompt,
      temperature: PromptTemplates.conversationTemperature,
      maxTokens: PromptTemplates.conversationMaxTokens,
      stop: req.stop,
    );
  }

  /// Streams the next AI response tokens in a mock interview or English practice session.
  Stream<String> streamSessionReply({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    int totalTarget = 8,
  }) async* {
    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter API key is missing. Please enter your API key in Settings.',
        provider: activeProvider.value,
      );
    }

    if (userInput.trim().isEmpty) {
      throw const AiException('User response cannot be empty.');
    }

    final req = _buildSessionRequest(
      userInput: userInput,
      transcriptHistory: transcriptHistory,
      sessionController: sessionController,
      totalTarget: totalTarget,
    );

    yield* streamChatMessage(
      messages: req.messages,
      systemPrompt: req.systemPrompt,
      temperature: PromptTemplates.conversationTemperature,
      maxTokens: PromptTemplates.conversationMaxTokens,
      stop: req.stop,
    );
  }

  /// Performs a single silent retry when a streamed reply emitted raw
  /// bracketed/template placeholders (`[..]`, `{{..}}`).
  Future<String> retryReplyWithoutPlaceholders({
    required String rawReply,
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    int totalTarget = 8,
  }) async {
    final req = _buildSessionRequest(
      userInput: userInput,
      transcriptHistory: transcriptHistory,
      sessionController: sessionController,
      totalTarget: totalTarget,
    );

    final retryMessages = <Map<String, String>>[
      ...req.messages,
      {'role': 'assistant', 'content': rawReply},
      {'role': 'user', 'content': PromptTemplates.placeholderRetryInstruction},
    ];

    return sendChatMessage(
      messages: retryMessages,
      systemPrompt: req.systemPrompt,
      temperature: PromptTemplates.conversationTemperature,
      maxTokens: PromptTemplates.conversationMaxTokens,
      stop: req.stop,
      sanitizeOutput: true,
      enforceSentenceLimit: true,
    );
  }

  /// Streams the opening interview/conversation greeting and first question
  /// directly from the configured AI provider (no static fallback messages).
  Stream<String> streamInitialQuestion({
    SessionController? sessionController,
    String? candidateName,
    int totalTarget = 8,
  }) async* {
    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter API key is missing. Please enter your API key in Settings.',
        provider: activeProvider.value,
      );
    }

    final resolvedName = candidateName ??
        (Get.isRegistered<ProfileController>()
            ? Get.find<ProfileController>().fullName
            : null);

    final topic = (sessionController?.isCustomTopic == true &&
            sessionController?.customTopicController.text.trim().isNotEmpty ==
                true)
        ? sessionController!.customTopicController.text.trim()
        : sessionController?.selectedTopic.value;

    final triggerPrompt = PromptTemplates.buildInitialUserTrigger(
      module:
          sessionController?.selectedModule.value ?? PracticeModule.mockInterview,
      role: sessionController?.targetJobRole.value,
      topic: topic,
      targetCompany: sessionController?.targetCompanyController.text.trim(),
      candidateName: resolvedName,
    );

    final req = _buildSessionRequest(
      userInput: triggerPrompt,
      transcriptHistory: const [],
      sessionController: sessionController,
      totalTarget: totalTarget,
    );

    yield* streamChatMessage(
      messages: req.messages,
      systemPrompt: req.systemPrompt,
      temperature: PromptTemplates.conversationTemperature,
      maxTokens: PromptTemplates.conversationMaxTokens,
      stop: req.stop,
    );
  }

  /// Generates the opening interview/conversation greeting and first question
  /// from the configured AI provider (no static fallback messages).
  Future<String> generateInitialQuestion({
    SessionController? sessionController,
    required PracticeModule module,
    String? role,
    String? topic,
    DifficultyLevel? difficulty,
    InterviewType? interviewType,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
    String? targetCompany,
    String? education,
    AiPersonality? personality,
    LanguageDialect? dialect,
    String? candidateName,
  }) async {
    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter API key is missing. Please enter your API key in Settings.',
        provider: activeProvider.value,
      );
    }

    final resolvedName = candidateName ??
        (Get.isRegistered<ProfileController>()
            ? Get.find<ProfileController>().fullName
            : null);

    final triggerPrompt = PromptTemplates.buildInitialUserTrigger(
      module: module,
      role: role,
      topic: topic,
      targetCompany: targetCompany,
      candidateName: resolvedName,
    );

    final systemPrompt = module == PracticeModule.mockInterview
        ? PromptTemplates.buildMockInterviewSystemPrompt(
            role: role ?? 'Software Engineer',
            education: education,
            interviewType: interviewType ?? InterviewType.technical,
            targetCompany: targetCompany,
            technicalSkills: technicalSkills,
            softSkills: softSkills,
            difficulty: difficulty ?? DifficultyLevel.intermediate,
            candidateName: resolvedName,
          )
        : PromptTemplates.buildEnglishConversationSystemPrompt(
            topic: topic ?? 'Daily Life',
            difficulty: difficulty ?? DifficultyLevel.intermediate,
            personality: personality ?? AiPersonality.friendly,
            dialect: dialect ?? LanguageDialect.english,
            candidateName: resolvedName,
          );

    return sendChatMessage(
      messages: [
        {'role': 'user', 'content': triggerPrompt},
      ],
      systemPrompt: systemPrompt,
      temperature: PromptTemplates.conversationTemperature,
      maxTokens: PromptTemplates.conversationMaxTokens,
      stop: PromptTemplates.conversationStopSequences,
      sanitizeOutput: true,
      enforceSentenceLimit: true,
    );
  }

  /// Generates a comprehensive AI evaluation from the complete session transcript.
  /// Reports insufficient data if the student transcript lacks substantive answers.
  Future<SessionEvaluationResult> generateSessionEvaluation({
    required List<TranscriptMessage> transcriptHistory,
    required PracticeModule module,
    String? role,
    String? topic,
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
    InterviewType? interviewType,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
    String? targetCompany,
    String? education,
    Duration? sessionDuration,
  }) async {
    final userMessages = transcriptHistory
        .where((m) => !m.isAi && m.text.trim().isNotEmpty)
        .toList();

    final totalUserWords = userMessages.fold<int>(
      0,
      (sum, m) => sum + m.text.trim().split(RegExp(r'\s+')).length,
    );

    // If the transcript is insufficient, clearly report insufficient data without fabricating scores
    if (userMessages.isEmpty || totalUserWords < 3) {
      final isInterview = module == PracticeModule.mockInterview;
      final metricTitles = isInterview
          ? const [
              'Confidence',
              'Communication Skills',
              'Answer Quality',
              'Technical Knowledge',
              'Problem-Solving Skills',
              'Answer Structure',
              'English Fluency',
              'Professionalism',
              'Interview Readiness',
              'Response Relevance',
            ]
          : const [
              'English Fluency',
              'Grammar',
              'Vocabulary',
              'Pronunciation',
              'Confidence',
              'Sentence Formation',
              'Speaking Clarity',
              'Comprehension',
              'Conversation Skills',
              'Filler Word Control',
            ];

      return SessionEvaluationResult(
        overallScore: 0,
        overallGrade: 'Insufficient Data',
        summary:
            'Insufficient conversation data to evaluate. No substantive student answers were recorded during this session.',
        metrics: metricTitles
            .map(
              (title) => FeedbackMetric(
                title: title,
                score: 0,
                icon: FeedbackMetric.iconForTitle(title),
                status: 'Insufficient Data',
              ),
            )
            .toList(),
        keyStrengths: const ['No evaluated answers recorded.'],
        areasToImprove: const [
          'Provide spoken or written answers during the practice session to receive feedback.',
        ],
        improvementTips: const [
          'Answer each question with 2-3 substantive sentences so the AI can evaluate your performance.',
        ],
      );
    }

    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Configure an AI provider in Settings to evaluate sessions.'
            : 'OpenRouter API key is missing. Configure an AI provider in Settings to evaluate sessions.',
        provider: activeProvider.value,
      );
    }

    final speakingMetrics = TranscriptEvaluator.computeSpeakingMetrics(
      transcriptHistory,
      sessionDuration: sessionDuration,
    );

    final evalPrompts = PromptTemplates.buildEvaluationPrompts(
      module: module,
      transcriptHistory: transcriptHistory,
      metrics: speakingMetrics,
      role: role,
      topic: topic,
      difficulty: difficulty,
      technicalSkills: technicalSkills,
      softSkills: softSkills,
      targetCompany: targetCompany,
    );

    final rawReply = await sendChatMessage(
      messages: [
        {'role': 'user', 'content': evalPrompts.userPrompt},
      ],
      systemPrompt: evalPrompts.systemPrompt,
      temperature: PromptTemplates.evaluationTemperature,
      maxTokens: PromptTemplates.evaluationMaxTokens,
      sanitizeOutput: false,
      enforceSentenceLimit: false,
    );

    final evaluation = _parseEvaluationJson(
      rawReply,
      module,
      speakingMetrics: speakingMetrics,
    );
    if (evaluation == null) {
      throw const AiException(
        'Failed to parse valid evaluation results from AI provider response.',
      );
    }
    return evaluation;
  }

  SessionEvaluationResult? _parseEvaluationJson(
    String rawText,
    PracticeModule module, {
    SpeakingMetricsSummary? speakingMetrics,
  }) {
    try {
      var cleaned = rawText
          .replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '')
          .trim();
      final codeBlockMatch = RegExp(
        r'```(?:json)?\s*([\s\S]*?)\s*```',
      ).firstMatch(cleaned);
      if (codeBlockMatch != null && codeBlockMatch.group(1) != null) {
        cleaned = codeBlockMatch.group(1)!.trim();
      }

      final startIdx = cleaned.indexOf('{');
      final endIdx = cleaned.lastIndexOf('}');
      if (startIdx != -1 && endIdx != -1 && endIdx > startIdx) {
        cleaned = cleaned.substring(startIdx, endIdx + 1);
      }

      final Map<String, dynamic> data =
          jsonDecode(cleaned) as Map<String, dynamic>;
      final rawScore = data['overall_score'];
      if (rawScore is! num) {
        return null;
      }
      final overallScore = rawScore.toInt().clamp(0, 100);

      final overallGrade = data['overall_grade']?.toString().trim();
      if (overallGrade == null || overallGrade.isEmpty) {
        return null;
      }

      final summary = TextSanitizer.sanitize(
        data['summary']?.toString().trim() ?? '',
        enforceSentenceLimit: false,
        stripOpener: false,
      );

      final metrics = <FeedbackMetric>[];
      final rawMetrics = data['metrics'];
      if (rawMetrics is List && rawMetrics.isNotEmpty) {
        for (final item in rawMetrics) {
          if (item is Map) {
            final title = item['title']?.toString() ?? '';
            final score =
                (item['score'] as num?)?.toInt().clamp(0, 100) ?? overallScore;
            final status = item['status']?.toString() ??
                (score >= 90
                    ? 'Excellent'
                    : (score >= 75
                        ? 'Strong'
                        : (score >= 60 ? 'Good' : 'Needs Improvement')));
            metrics.add(
              FeedbackMetric(
                title: title,
                score: score,
                icon: FeedbackMetric.iconForTitle(title),
                status: status,
              ),
            );
          }
        }
      } else if (data.containsKey('communication') ||
          data.containsKey('fluency') ||
          data.containsKey('grammar') ||
          data.containsKey('confidence')) {
        int scoreOr(String key) =>
            ((data[key] as num?)?.toInt() ?? overallScore).clamp(0, 100);

        metrics.addAll(
          TranscriptEvaluator.buildMetricsFromCoreScores(
            module: module,
            overallScore: overallScore,
            communication: scoreOr('communication'),
            fluency: scoreOr('fluency'),
            grammar: scoreOr('grammar'),
            confidence: scoreOr('confidence'),
            technicalRelevance: scoreOr('technical_relevance'),
            speakingMetrics: speakingMetrics ??
                const SpeakingMetricsSummary(
                  wordsPerMinute: 110,
                  fillerCount: 0,
                  answerCount: 1,
                  avgAnswerWords: 15,
                  minAnswerWords: 15,
                  maxAnswerWords: 15,
                  weakestAnswer: '',
                ),
          ),
        );
      }

      if (metrics.isEmpty) return null;

      List<String> parseList(List<String> keys) {
        for (final k in keys) {
          final raw = data[k];
          if (raw is List) {
            return raw
                .map(
                  (e) => TextSanitizer.sanitize(
                    e.toString(),
                    enforceSentenceLimit: false,
                    stripOpener: false,
                  ),
                )
                .where((s) => s.isNotEmpty)
                .toList();
          }
        }
        return const [];
      }

      final strengths = parseList(['strengths', 'key_strengths']);
      final areas = parseList(['improvements', 'areas_to_improve']);
      final nextSteps = parseList(['next_steps', 'improvement_tips']);
      final sampleUpgrade = TextSanitizer.sanitize(
        data['improved_sample_answer']?.toString() ?? '',
        enforceSentenceLimit: false,
        stripOpener: false,
      );

      final tips = <String>[
        if (sampleUpgrade.isNotEmpty) 'Sample Answer Upgrade: $sampleUpgrade',
        ...nextSteps,
      ];

      return SessionEvaluationResult(
        overallScore: overallScore,
        overallGrade: overallGrade,
        summary: summary,
        metrics: metrics,
        keyStrengths: strengths,
        areasToImprove: areas,
        improvementTips: tips,
        improvedSampleAnswer: sampleUpgrade.isNotEmpty ? sampleUpgrade : null,
        nextSteps: nextSteps,
      );
    } catch (e) {
      debugPrint('[AiService] Error parsing AI evaluation JSON: $e');
      return null;
    }
  }
}
