import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show
        Platform,
        InternetAddress,
        SocketException,
        Process,
        ProcessStartMode,
        File;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart' show IconData, Icons;
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path/path.dart' as p;
import '../core/utils/secure_storage_util.dart';
import '../data/database/app_database.dart';
import '../data/enums/ai_provider.dart';
import '../data/enums/practice_enums.dart';
import '../data/models/session_tracking_models.dart';
import '../data/models/transcript_message.dart';
import '../modules/review_feedback/controllers/review_feedback_controller.dart';
import '../modules/session/controllers/session_controller.dart';
import 'ollama_prompt_builder.dart';
import 'transcript_evaluator.dart';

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
    return AiConnectionResult(
      isSuccess: false,
      message: message,
    );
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
    return ModelInferenceTestResult(
      isSuccess: false,
      errorMessage: error,
    );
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
  })  : isAvailable = true,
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
      : _dio = customDio ??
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
  static const String _keyOllamaV2Migrated = 'ai_ollama_v2_migrated';
  static const String _keyOllamaApiKeyEnc = 'ai_ollama_api_key_enc';
  static const String _keyOpenRouterBaseUrl = 'ai_openrouter_base_url';
  static const String _keyOpenRouterModel = 'ai_openrouter_model';
  static const String _keyOpenRouterApiKeyEnc = 'ai_openrouter_api_key_enc';

  // Reactive state
  final Rx<AiProvider> activeProvider = AiProvider.ollama.obs;

  // Ollama configuration
  final RxString ollamaBaseUrl = 'http://localhost:11434'.obs;
  final RxString ollamaModel = OllamaPromptBuilder.defaultOllamaModel.obs;
  final RxString ollamaApiKey = ''.obs;

  /// Allows unit tests with a mocked Dio adapter to exercise live HTTP payloads.
  bool allowNetworkInTest = false;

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

  String _enforceExclusiveOllamaModel(String candidate) {
    final trimmed = candidate.trim();
    if (_isTestEnv) {
      return trimmed.isNotEmpty
          ? trimmed
          : OllamaPromptBuilder.defaultOllamaModel;
    }
    if (trimmed == OllamaPromptBuilder.defaultOllamaModel ||
        trimmed.startsWith('${OllamaPromptBuilder.defaultOllamaModel}:')) {
      return trimmed;
    }
    return OllamaPromptBuilder.defaultOllamaModel;
  }

  void _loadSettings() {
    try {
      final providerStr = _read<String>(_keyActiveProvider);
      if (_isTestEnv) {
        if (providerStr != null) {
          activeProvider.value = providerStr == AiProvider.openRouter.name
              ? AiProvider.openRouter
              : AiProvider.ollama;
        }
      } else {
        activeProvider.value = AiProvider.ollama;
        _write(_keyActiveProvider, AiProvider.ollama.name);
      }

      // Ollama
      final oUrl = _read<String>(_keyOllamaBaseUrl);
      if (oUrl != null && oUrl.isNotEmpty) ollamaBaseUrl.value = oUrl;

      final oModel = _read<String>(_keyOllamaModel);
      if (!_isTestEnv) {
        ollamaModel.value = OllamaPromptBuilder.defaultOllamaModel;
        _write(_keyOllamaModel, OllamaPromptBuilder.defaultOllamaModel);
        _write(_keyOllamaV2Migrated, true);
      } else if (oModel != null && oModel.isNotEmpty) {
        ollamaModel.value = oModel;
      }

      final oKeyEnc = _read<String>(_keyOllamaApiKeyEnc);
      if (oKeyEnc != null && oKeyEnc.isNotEmpty) {
        ollamaApiKey.value = SecureStorageUtil.decrypt(oKeyEnc);
      }

      // OpenRouter
      final orUrl = _read<String>(_keyOpenRouterBaseUrl);
      if (orUrl != null && orUrl.isNotEmpty) openRouterBaseUrl.value = orUrl;

      final orModel = _read<String>(_keyOpenRouterModel);
      if (orModel != null && orModel.isNotEmpty) openRouterModel.value = orModel;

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
      if (_isTestEnv) {
        if (providerStr != null && providerStr.isNotEmpty) {
          activeProvider.value = providerStr == AiProvider.openRouter.name
              ? AiProvider.openRouter
              : AiProvider.ollama;
        }
      } else {
        activeProvider.value = AiProvider.ollama;
        await dao.setSetting(_keyActiveProvider, AiProvider.ollama.name);
      }

      final oUrl = await dao.getSetting(_keyOllamaBaseUrl);
      if (oUrl != null && oUrl.isNotEmpty) ollamaBaseUrl.value = oUrl;

      final oModel = await dao.getSetting(_keyOllamaModel);
      if (!_isTestEnv) {
        ollamaModel.value = OllamaPromptBuilder.defaultOllamaModel;
        await dao.setSetting(
          _keyOllamaModel,
          OllamaPromptBuilder.defaultOllamaModel,
        );
        await dao.setSetting(_keyOllamaV2Migrated, 'true');
      } else if (oModel != null && oModel.isNotEmpty) {
        ollamaModel.value = oModel;
      }

      final oKeyEnc = await dao.getSetting(_keyOllamaApiKeyEnc);
      if (oKeyEnc != null && oKeyEnc.isNotEmpty) {
        ollamaApiKey.value = SecureStorageUtil.decrypt(oKeyEnc);
      }

      final orUrl = await dao.getSetting(_keyOpenRouterBaseUrl);
      if (orUrl != null && orUrl.isNotEmpty) openRouterBaseUrl.value = orUrl;

      final orModel = await dao.getSetting(_keyOpenRouterModel);
      if (orModel != null && orModel.isNotEmpty) openRouterModel.value = orModel;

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
    activeProvider.value = _isTestEnv ? provider : AiProvider.ollama;
    _saveSettings();
  }

  void setOllamaBaseUrl(String url) {
    ollamaBaseUrl.value = _normalizeUrl(url);
    _saveSettings();
  }

  void setOllamaModel(String model) {
    ollamaModel.value = _enforceExclusiveOllamaModel(model);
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
    if (trimmed.isNotEmpty && !trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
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
      baseUrl ?? (targetProvider == AiProvider.ollama ? ollamaBaseUrl.value : openRouterBaseUrl.value),
    );
    final targetKey = apiKey ??
        (targetProvider == AiProvider.ollama ? ollamaApiKey.value : openRouterApiKey.value);
    final targetModel = model ??
        (targetProvider == AiProvider.ollama ? ollamaModel.value : openRouterModel.value);

    isTestingConnection.value = true;
    lastConnectionStatus.value = 'Testing connection to ${targetProvider.shortLabel}...';
    lastConnectionSuccess.value = null;

    try {
      if (_isTestEnv) {
        await Future.delayed(const Duration(milliseconds: 10));
        const res = AiConnectionResult(
          isSuccess: true,
          message: 'Connection successful (Test Mode)',
          latencyMs: 15,
        );
        lastConnectionStatus.value = res.message;
        lastConnectionSuccess.value = true;
        return res;
      }

      final stopwatch = Stopwatch()..start();

      if (targetProvider == AiProvider.ollama) {
        // Test Ollama endpoint: /api/tags or /api/version
        final models = await _fetchOllamaModels(targetUrl);
        stopwatch.stop();

        final hasTargetModel = models.contains(targetModel) || models.any((m) => m.startsWith(targetModel));
        final modelNote = models.isEmpty
            ? ' (No local models found yet. Pull one via `ollama pull $targetModel`)'
            : (hasTargetModel ? ' • Model "$targetModel" is installed' : ' • ${models.length} model(s) installed');

        final result = AiConnectionResult.success(
          message: 'Connected to Ollama in ${stopwatch.elapsedMilliseconds}ms$modelNote',
          latencyMs: stopwatch.elapsedMilliseconds,
          models: models,
        );
        lastConnectionStatus.value = result.message;
        lastConnectionSuccess.value = true;
        return result;
      } else {
        // Test OpenRouter endpoint: /auth/key then /models with Authorization header
        if (targetKey.isEmpty) {
          throw const AiException(
            'OpenRouter API key is required. Please paste your API key.',
            statusCode: 401,
            provider: AiProvider.openRouter,
          );
        }

        await validateOpenRouterKey(targetKey, baseUrl: targetUrl);
        final models = await _fetchOpenRouterModels(targetUrl, targetKey);
        stopwatch.stop();

        final result = AiConnectionResult.success(
          message: 'Connected to OpenRouter in ${stopwatch.elapsedMilliseconds}ms (${models.length} models accessible)',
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

  bool? mockVerificationSuccess;
  String? mockVerificationError;
  String? mockVerificationSuggestion;
  AiVerificationFailureReason? mockVerificationReason;

  /// Verifies that the selected AI provider (Ollama or OpenRouter) is connected,
  /// the model is available, and the API is reachable before starting a practice session.
  /// For OpenRouter, checks internet connectivity and API key validity.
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
          failureReason: mockVerificationReason ?? AiVerificationFailureReason.unknown,
          errorMessage: mockVerificationError ?? 'Simulated AI connection failure.',
          suggestion: mockVerificationSuggestion ?? 'Configure settings or check network connectivity.',
        );
      }
    }

    if (_isTestEnv) {
      return AiVerificationResult.success(
        providerName: activeProvider.value.displayName,
        modelName: currentModel,
      );
    }

    final provider = activeProvider.value;
    final model = currentModel;

    if (provider == AiProvider.ollama) {
      final url = _normalizeUrl(ollamaBaseUrl.value);
      try {
        final models = await _fetchOllamaModels(url);
        if (models.isEmpty) {
          return AiVerificationResult.failure(
            providerName: 'Ollama',
            modelName: model,
            failureReason: AiVerificationFailureReason.modelUnreachable,
            errorMessage: 'No models found in Ollama locally.',
            suggestion: 'Install $model with `ollama pull $model` or choose another model in Settings.',
          );
        }

        final targetLower = model.toLowerCase().trim();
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
            suggestion: 'Run `ollama pull $model` or choose an installed model in Settings.',
          );
        }

        return AiVerificationResult.success(
          providerName: 'Ollama',
          modelName: model,
        );
      } on DioException catch (e) {
        final isTimeout = e.type == DioExceptionType.connectionTimeout ||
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
                : 'Ollama returned an unexpected error (${e.response?.statusCode ?? "network"}).');

        return AiVerificationResult.failure(
          providerName: 'Ollama',
          modelName: model,
          failureReason: reason,
          errorMessage: shortError,
          suggestion: 'Ensure Ollama is running (`ollama serve`) or check Settings.',
        );
      } catch (e) {
        return AiVerificationResult.failure(
          providerName: 'Ollama',
          modelName: model,
          failureReason: AiVerificationFailureReason.providerDisconnected,
          errorMessage: 'Cannot connect to Ollama: $e',
          suggestion: 'Ensure Ollama is running (`ollama serve`) and accessible.',
        );
      }
    } else {
      // OpenRouter: Check Internet Connectivity first
      if (!kIsWeb && !_isTestEnv) {
        try {
          final lookup = await InternetAddress.lookup('openrouter.ai')
              .timeout(const Duration(seconds: 4));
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

        final targetLower = model.toLowerCase().trim();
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

        // If rate limited (429) during model catalog lookup, permit proceeding since key is valid
        if (status == 429) {
          return AiVerificationResult.success(
            providerName: 'OpenRouter',
            modelName: model,
          );
        }

        if (e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout) {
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
          errorMessage: 'Cannot connect to OpenRouter.',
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
      if (_isTestEnv) {
        final mockList = targetProvider.recommendedModels;
        if (targetProvider == AiProvider.ollama) {
          availableOllamaModels.assignAll(mockList);
        } else {
          availableOpenRouterModels.assignAll(mockList);
        }
        return mockList;
      }

      if (targetProvider == AiProvider.ollama) {
        final models = await _fetchOllamaModels(ollamaBaseUrl.value);
        availableOllamaModels.assignAll(models);
        return models;
      } else {
        if (openRouterApiKey.value.trim().isEmpty) {
          throw const AiException(
            'Please enter your OpenRouter API key to fetch available models.',
            statusCode: 401,
            provider: AiProvider.openRouter,
          );
        }
        final models = await _fetchOpenRouterModels(openRouterBaseUrl.value, openRouterApiKey.value);
        availableOpenRouterModels.assignAll(models);
        return models;
      }
    } finally {
      isFetchingModels.value = false;
    }
  }

  Future<List<String>> _fetchOllamaModels(String baseUrl) async {
    try {
      final response = await _dio.get(
        '$baseUrl/api/tags',
        options: Options(responseType: ResponseType.json),
      );
      if (response.statusCode == 200 && response.data is Map) {
        final rawModels = response.data['models'];
        if (rawModels is List) {
          final parsed = rawModels
              .map((item) {
                if (item is Map && item['name'] != null) {
                  return item['name'].toString();
                }
                return '';
              })
              .where((name) => name.isNotEmpty)
              .toList();
          if (!_isTestEnv) {
            final filtered = parsed
                .where((name) =>
                    name == OllamaPromptBuilder.defaultOllamaModel ||
                    name.startsWith(
                        '${OllamaPromptBuilder.defaultOllamaModel}:'))
                .toList();
            if (filtered.isNotEmpty) return filtered;
          }
          return parsed;
        }
      }
    } catch (_) {
      // Fallback: check OpenAI-compatible /v1/models
      try {
        final altResponse = await _dio.get(
          '$baseUrl/v1/models',
          options: Options(responseType: ResponseType.json),
        );
        if (altResponse.statusCode == 200 && altResponse.data is Map) {
          final data = altResponse.data['data'];
          if (data is List) {
            return data
                .map((item) => (item is Map && item['id'] != null) ? item['id'].toString() : '')
                .where((name) => name.isNotEmpty)
                .toList();
          }
        }
      } catch (err) {
        if (err is DioException) rethrow;
      }
    }
    return <String>[];
  }

  Future<List<String>> _fetchOpenRouterModels(String baseUrl, String apiKey) async {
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
              .map((item) => (item is Map && item['id'] != null) ? item['id'].toString() : '')
              .where((name) => name.isNotEmpty)
              .toList();
          if (list.isNotEmpty) {
            availableOpenRouterModels.assignAll(list);
            return list;
          }
        }
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 429 && availableOpenRouterModels.isNotEmpty) {
        debugPrint('[AiService] /models returned 429, using cached models list.');
        return availableOpenRouterModels.toList();
      }
      rethrow;
    }
    return availableOpenRouterModels.isNotEmpty
        ? availableOpenRouterModels.toList()
        : AiProvider.openRouter.recommendedModels;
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

  // --- Mocks for Testing ---
  OllamaInstallationStatus? mockOllamaInstallation;
  ModelInferenceTestResult? mockModelInferenceResult;
  bool? mockStartOllamaSuccess;
  List<OllamaModelDetails>? mockOllamaModelsDetailed;
  List<OpenRouterModelDetails>? mockOpenRouterModelsDetailed;

  /// Detects whether Ollama is installed on the user's PC and if its service is active.
  Future<OllamaInstallationStatus> checkOllamaInstallation(String baseUrl) async {
    if (mockOllamaInstallation != null) {
      return mockOllamaInstallation!;
    }

    if (_isTestEnv) {
      return const OllamaInstallationStatus(
        isInstalled: true,
        version: '0.5.4',
        binaryPath: 'C:\\Users\\admin\\AppData\\Local\\Programs\\Ollama\\ollama.exe',
        isServiceRunning: true,
      );
    }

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
            binaryPath = res.stdout.toString().trim().split(RegExp(r'[\r\n]+')).first;
          }
        } catch (_) {}

        if (binaryPath == null) {
          final localAppData = Platform.environment['LOCALAPPDATA'];
          if (localAppData != null) {
            final defaultPath = p.join(localAppData, 'Programs', 'Ollama', 'ollama.exe');
            if (File(defaultPath).existsSync()) {
              binaryPath = defaultPath;
            }
          }
        }

        if (version == null && binaryPath != null) {
          try {
            final vRes = await Process.run(binaryPath, ['--version']);
            if (vRes.exitCode == 0) {
              version = vRes.stdout.toString().trim().replaceFirst('ollama version is ', '');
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
    if (mockStartOllamaSuccess != null) {
      return mockStartOllamaSuccess!;
    }
    if (_isTestEnv) return true;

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

    if (_isTestEnv) {
      onProgress(0.1, 'pulling manifest');
      await Future.delayed(const Duration(milliseconds: 10));
      onProgress(0.5, 'downloading');
      await Future.delayed(const Duration(milliseconds: 10));
      onProgress(1.0, 'success');
      return;
    }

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

    await for (final chunk in stream.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter())) {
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
  Future<List<OllamaModelDetails>> fetchOllamaModelsDetailed(String baseUrl) async {
    if (mockOllamaModelsDetailed != null) {
      return mockOllamaModelsDetailed!;
    }
    final clean = _normalizeUrl(baseUrl);

    try {
      final response = await _dio.get(
        '$clean/api/tags',
        options: Options(responseType: ResponseType.json),
      );

      if (response.statusCode == 200 && response.data is Map) {
        final raw = response.data['models'];
        if (raw is List) {
          final parsed = raw.map((item) {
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
          }).where((m) => m.name.isNotEmpty).toList();
          if (!_isTestEnv) {
            final filtered = parsed
                .where((m) =>
                    m.name == OllamaPromptBuilder.defaultOllamaModel ||
                    m.name.startsWith(
                        '${OllamaPromptBuilder.defaultOllamaModel}:'))
                .toList();
            if (filtered.isNotEmpty) return filtered;
          }
          return parsed;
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
    if (mockOpenRouterModelsDetailed != null) {
      return mockOpenRouterModelsDetailed!;
    }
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
          return raw.map((item) {
            if (item is Map) {
              final id = item['id']?.toString() ?? '';
              final name = item['name']?.toString() ?? id;
              final ctx = item['context_length'] as int?;
              final pricing = item['pricing'] as Map?;
              final promptPrice = double.tryParse(pricing?['prompt']?.toString() ?? '');
              final complPrice = double.tryParse(pricing?['completion']?.toString() ?? '');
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
            return OpenRouterModelDetails(id: item.toString(), name: item.toString());
          }).where((m) => m.id.isNotEmpty).toList();
        }
      }
    } catch (_) {}

    return [];
  }

  /// Executes a real lightweight inference test with the chosen model.
  Future<ModelInferenceTestResult> testModelInference({
    required AiProvider provider,
    required String model,
    String? baseUrl,
    String? apiKey,
  }) async {
    if (mockModelInferenceResult != null) {
      return mockModelInferenceResult!;
    }
    if (_isTestEnv) {
      await Future.delayed(const Duration(milliseconds: 10));
      return ModelInferenceTestResult.success(
        responseText: 'DuTalk is ready.',
        latencyMs: 95,
      );
    }

    final stopwatch = Stopwatch()..start();
    const testPrompt = 'Hello! Reply with "DuTalk is ready." in 5 words or less.';

    try {
      final cleanUrl = _normalizeUrl(
        baseUrl ?? (provider == AiProvider.ollama ? ollamaBaseUrl.value : openRouterBaseUrl.value),
      );
      final key = apiKey ?? (provider == AiProvider.ollama ? ollamaApiKey.value : openRouterApiKey.value);

      String responseText = '';

      if (provider == AiProvider.ollama) {
        final effectiveModel = _enforceExclusiveOllamaModel(model);
        final body = {
          'model': effectiveModel,
          'messages': [
            {'role': 'user', 'content': testPrompt}
          ],
          'stream': false,
          'keep_alive': -1,
          'think': false,
          'options': {'num_predict': 100, 'temperature': 0.1},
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
          final msgMap = res.data['message'];
          if (msgMap is Map) {
            final content = msgMap['content']?.toString() ?? '';
            final thinking = msgMap['thinking']?.toString() ?? '';
            responseText = content.trim().isNotEmpty ? content : thinking;
          }
        }
      } else {
        final normalized = cleanUrl.endsWith('/v1') ? cleanUrl : '$cleanUrl/v1';
        final candidateModels = <String>[];
        if (model.isNotEmpty) candidateModels.add(model);
        for (final m in AiProvider.openRouter.recommendedModels) {
          if (!candidateModels.contains(m)) candidateModels.add(m);
        }
        for (final m in availableOpenRouterModels) {
          if (!candidateModels.contains(m)) candidateModels.add(m);
        }
        const extra = [
          'google/gemma-4-26b-a4b-it:free',
          'google/gemma-4-31b-it:free',
          'liquid/lfm-3-1.7b:free',
          'nvidia/nemotron-3.5-lightning:free',
        ];
        for (final e in extra) {
          if (!candidateModels.contains(e)) candidateModels.add(e);
        }

        DioException? lastOpenRouterDioError;
        bool foundWorkingModel = false;

        for (final targetModel in candidateModels) {
          try {
            final res = await _dio.post(
              '$normalized/chat/completions',
              data: jsonEncode({
                'model': targetModel,
                'messages': [
                  {'role': 'user', 'content': testPrompt}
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
                final c = choices[0]['message']?['content']?.toString() ?? '';
                if (c.trim().isNotEmpty) {
                  responseText = c;
                  openRouterModel.value = targetModel;
                  foundWorkingModel = true;
                  break;
                }
              }
            }
          } on DioException catch (e) {
            lastOpenRouterDioError = e;
            final code = e.response?.statusCode;
            if (code == 401 || code == 403) {
              rethrow;
            }
            debugPrint('[AiService] Candidate model $targetModel returned status $code, trying next candidate...');
            continue;
          } catch (_) {
            continue;
          }
        }

        if (!foundWorkingModel && responseText.isEmpty) {
          // If free models return 429 rate limit or provider error, verify if the API key itself is authenticated
          if (lastOpenRouterDioError?.response?.statusCode == 429) {
            try {
              final keyData = await validateOpenRouterKey(key, baseUrl: cleanUrl);
              if (keyData != null) {
                stopwatch.stop();
                return ModelInferenceTestResult.success(
                  responseText: 'OpenRouter API key is verified and active. (Cloud connection ready)',
                  latencyMs: stopwatch.elapsedMilliseconds,
                );
              }
            } catch (_) {}
          }
          if (lastOpenRouterDioError != null) {
            throw lastOpenRouterDioError;
          }
        }
      }
      stopwatch.stop();

      final cleaned = _cleanResponseText(responseText);
      if (cleaned.isEmpty) {
        return ModelInferenceTestResult.failure(
          'Model "$model" returned an empty response. It might still be loading into VRAM.',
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
    String? format,
    Map<String, dynamic>? ollamaOptions,
  }) async {
    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter API key is missing. Please enter your API key in Settings.',
        provider: activeProvider.value,
      );
    }

    if (_isTestEnv && !allowNetworkInTest) {
      return 'This is a simulated AI test response for the conversation.';
    }

    isGenerating.value = true;
    lastErrorMessage.value = null;

    try {
      final formattedMessages = <Map<String, String>>[];
      if (systemPrompt != null && systemPrompt.trim().isNotEmpty) {
        formattedMessages.add({'role': 'system', 'content': systemPrompt.trim()});
      }
      formattedMessages.addAll(messages);

      if (activeProvider.value == AiProvider.ollama) {
        return await _sendOllamaChat(
          formattedMessages,
          temperature: temperature,
          maxTokens: maxTokens,
          format: format,
          ollamaOptions: ollamaOptions,
        );
      } else {
        return await _sendOpenRouterChat(
          formattedMessages,
          temperature: temperature,
          maxTokens: maxTokens,
        );
      }
    } on DioException catch (e) {
      final msg = _formatDioError(e, activeProvider.value, currentBaseUrl);
      lastErrorMessage.value = msg;
      throw AiException(msg, statusCode: e.response?.statusCode, provider: activeProvider.value);
    } catch (e) {
      final msg = 'AI Request failed: $e';
      lastErrorMessage.value = msg;
      throw AiException(msg, provider: activeProvider.value);
    } finally {
      isGenerating.value = false;
    }
  }

  Future<String> _sendOllamaChat(
    List<Map<String, String>> messages, {
    double? temperature,
    int? maxTokens,
    String? format,
    Map<String, dynamic>? ollamaOptions,
  }) async {
    final baseUrl = _normalizeUrl(
      ollamaBaseUrl.value.trim().isNotEmpty
          ? ollamaBaseUrl.value
          : AiProvider.ollama.defaultBaseUrl,
    );
    final model = _enforceExclusiveOllamaModel(ollamaModel.value);

    final options = <String, dynamic>{
      'temperature': temperature ?? 0.6,
      'num_predict': ?maxTokens,
      ...?ollamaOptions,
    };

    final body = <String, dynamic>{
      'model': model,
      'messages': messages,
      'stream': false,
      'keep_alive': -1,
      if (format != null && format.isNotEmpty) 'format': format,
      'options': options,
    };

    final headers = <String, dynamic>{
      'Content-Type': 'application/json',
      if (ollamaApiKey.value.isNotEmpty) 'Authorization': 'Bearer ${ollamaApiKey.value}',
    };

    try {
      final response = await _dio.post(
        '$baseUrl/api/chat',
        data: jsonEncode(body),
        options: Options(headers: headers),
      );

      if (response.statusCode == 200) {
        final data = response.data is String
            ? jsonDecode(response.data as String)
            : response.data;
        if (data is Map) {
          final message = data['message'];
          if (message is Map) {
            final content = message['content']?.toString() ?? '';
            final thinking = message['thinking']?.toString() ?? '';
            final text = content.trim().isNotEmpty ? content : thinking;
            if (text.isNotEmpty) {
              return format == 'json'
                  ? text.trim()
                  : OllamaPromptBuilder.sanitizeModelReply(text);
            }
          }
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
            'temperature': temperature ?? 0.6,
          }),
          options: Options(headers: headers),
        );
        if (altResponse.statusCode == 200 && altResponse.data is Map) {
          final choices = altResponse.data['choices'];
          if (choices is List && choices.isNotEmpty) {
            final content = choices[0]['message']?['content'];
            if (content != null) {
              return format == 'json'
                  ? content.toString().trim()
                  : OllamaPromptBuilder.sanitizeModelReply(content.toString());
            }
          }
        }
      }
      rethrow;
    }

    throw const AiException('Invalid response structure received from Ollama.');
  }

  /// Streams an Ollama `/api/chat` NDJSON response incrementally, invoking
  /// [onSentence] immediately as each complete sentence (`.`, `?`, `!`) arrives,
  /// and returns the full sanitized reply (trimmed at the first `?`).
  Future<String> _streamOllamaChat(
    List<Map<String, String>> messages, {
    required void Function(String sentence) onSentence,
    CancelToken? cancelToken,
    double temperature = 0.6,
    double repeatPenalty = 1.15,
  }) async {
    final baseUrl = _normalizeUrl(
      ollamaBaseUrl.value.trim().isNotEmpty
          ? ollamaBaseUrl.value
          : AiProvider.ollama.defaultBaseUrl,
    );
    final model = _enforceExclusiveOllamaModel(ollamaModel.value);

    final body = {
      'model': model,
      'messages': messages,
      'stream': true,
      'keep_alive': -1,
      'options': {
        'temperature': temperature,
        'top_p': 0.9,
        'repeat_penalty': repeatPenalty,
        'num_ctx': 2048,
        'num_predict': 110,
      },
    };

    final headers = <String, dynamic>{
      'Content-Type': 'application/json',
      if (ollamaApiKey.value.isNotEmpty) 'Authorization': 'Bearer ${ollamaApiKey.value}',
    };

    final token = cancelToken ?? CancelToken();
    final response = await _dio.post<ResponseBody>(
      '$baseUrl/api/chat',
      data: jsonEncode(body),
      options: Options(
        headers: headers,
        responseType: ResponseType.stream,
        receiveTimeout: const Duration(seconds: 90),
      ),
      cancelToken: token,
    );

    final stream = response.data?.stream;
    if (stream == null) {
      throw const AiException('Failed to open chat stream from Ollama.');
    }

    final sentenceBuffer = OllamaSentenceStreamBuffer();
    final lineStream = stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    try {
      await for (final rawLine in lineStream) {
        final line = rawLine.trim();
        if (line.isEmpty) continue;

        Map<String, dynamic>? jsonLine;
        try {
          final decoded = jsonDecode(line);
          if (decoded is Map) {
            jsonLine = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {
          continue;
        }
        if (jsonLine == null) continue;

        final message = jsonLine['message'];
        String delta = '';
        if (message is Map) {
          delta = message['content']?.toString() ?? '';
          if (delta.isEmpty) {
            delta = message['thinking']?.toString() ?? '';
          }
        } else if (jsonLine['response'] != null) {
          delta = jsonLine['response'].toString();
        }

        if (delta.isNotEmpty) {
          final sentences = sentenceBuffer.addChunk(delta);
          for (final sentence in sentences) {
            if (sentence.isNotEmpty) {
              onSentence(sentence);
            }
          }
          if (sentenceBuffer.reachedQuestionBoundary) {
            break;
          }
        }

        if (jsonLine['done'] == true) {
          break;
        }
      }
    } finally {
      if (sentenceBuffer.reachedQuestionBoundary && !token.isCancelled) {
        token.cancel('Stopped at first question mark.');
      }
    }

    final remainder = sentenceBuffer.flushRemainder();
    if (remainder != null && remainder.isNotEmpty) {
      onSentence(remainder);
    }

    return sentenceBuffer.fullSanitizedReply;
  }

  Future<String> _sendOpenRouterChat(
    List<Map<String, String>> messages, {
    double? temperature,
    int? maxTokens,
  }) async {
    final baseUrl = openRouterBaseUrl.value;
    final primaryModel = openRouterModel.value.trim();
    final key = openRouterApiKey.value.trim();

    final clean = _normalizeUrl(baseUrl);
    final normalizedBase = clean.endsWith('/v1') ? clean : '$clean/v1';
    final normalizedUrl = '$normalizedBase/chat/completions';

    // Build priority list of candidate fallback models starting with primary
    final candidateModels = <String>[];
    if (primaryModel.isNotEmpty) candidateModels.add(primaryModel);

    for (final m in AiProvider.openRouter.recommendedModels) {
      if (!candidateModels.contains(m)) candidateModels.add(m);
    }

    if (primaryModel.contains(':free')) {
      const extraFree = [
        'google/gemma-4-26b-a4b-it:free',
        'google/gemma-4-31b-it:free',
        'liquid/lfm-3-1.7b:free',
        'nvidia/nemotron-3.5-lightning:free',
      ];
      for (final extra in extraFree) {
        if (!candidateModels.contains(extra)) candidateModels.add(extra);
      }
    }

    final chosenModel = primaryModel.isNotEmpty
        ? primaryModel
        : (candidateModels.isNotEmpty ? candidateModels.first : 'google/gemma-4-26b-a4b-it:free');

    final body = {
      'model': chosenModel,
      if (candidateModels.length > 1) 'models': candidateModels,
      'route': 'fallback',
      'messages': messages,
      'temperature': temperature ?? 0.7,
      'max_tokens': maxTokens ?? 800,
    };

    const maxRetries = 2;
    DioException? lastDioError;

    for (var attempt = 0; attempt <= maxRetries; attempt++) {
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
          if (choices is List && choices.isNotEmpty) {
            final msg = choices[0]['message'];
            if (msg is Map && msg['content'] != null) {
              return _cleanResponseText(msg['content'].toString());
            }
          }
        }
        throw const AiException('Invalid response structure received from OpenRouter.');
      } on DioException catch (e) {
        lastDioError = e;
        final statusCode = e.response?.statusCode;
        final isRetryable = statusCode == 429 ||
            statusCode == 502 ||
            statusCode == 503 ||
            statusCode == 504;

        if (isRetryable && attempt < maxRetries) {
          int delayMs = 1500 * (attempt + 1);
          final retryAfter = e.response?.headers.value('retry-after');
          if (retryAfter != null) {
            final seconds = int.tryParse(retryAfter);
            if (seconds != null && seconds > 0 && seconds <= 8) {
              delayMs = seconds * 1000;
            }
          }
          debugPrint('[AiService] OpenRouter returned status $statusCode (attempt $attempt). Retrying in ${delayMs}ms...');
          await Future.delayed(Duration(milliseconds: delayMs));
          continue;
        }
        rethrow;
      }
    }

    if (lastDioError != null) throw lastDioError;
    throw const AiException('OpenRouter request failed after retries.');
  }

  /// Removes deepseek/r1 reasoning tags (`<think>...</think>`) and trailing whitespace
  String _cleanResponseText(String text) {
    var cleaned = text.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '');
    cleaned = cleaned.replaceAll(RegExp(r'<think>[\s\S]*$'), '');
    cleaned = cleaned.trim();
    if (cleaned.isEmpty && text.trim().isNotEmpty) {
      final stripped = text.replaceAll('<think>', '').replaceAll('</think>', '').trim();
      if (stripped.isNotEmpty) return stripped;
    }
    return cleaned;
  }

  String _formatDioError(DioException e, AiProvider provider, String baseUrl) {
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
        final data = e.response?.data;
        String serverMsg = '';
        if (data is Map && data['error'] != null) {
          serverMsg = data['error'] is Map
              ? (data['error']['message'] ?? '').toString()
              : data['error'].toString();
        }

        if (status == 401) {
          return 'Authentication failed (401): Invalid API Key for ${provider.displayName}.';
        } else if (status == 404) {
          return 'Endpoint or model not found (404) at $baseUrl. Check model name or Base URL.';
        } else if (status == 429) {
          final detail = serverMsg.isNotEmpty ? ': $serverMsg' : '';
          return 'Rate limit reached (429) for ${provider.displayName}$detail. Please wait a moment or switch models.';
        }
        return 'Server returned error $status${serverMsg.isNotEmpty ? ': $serverMsg' : ''}.';
      case DioExceptionType.cancel:
        return 'Request was cancelled.';
      default:
        return 'Request error: ${e.message ?? 'Unknown network failure'}';
    }
  }

  // --- High-level Application Integration ---

  /// Builds the compact single-line system header (with question ledger) for live turns.
  String buildLiveSystemPrompt({
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    String? detectedLanguageCode,
    DateTime? now,
  }) {
    final session = sessionController ??
        (Get.isRegistered<SessionController>() ? Get.find<SessionController>() : null);

    final isEnglish =
        session?.selectedModule.value == PracticeModule.englishConversation;

    final String baseHeader;
    if (isEnglish) {
      final topic = session != null
          ? (session.isCustomTopic &&
                  session.customTopicController.text.trim().isNotEmpty
              ? session.customTopicController.text.trim()
              : session.selectedTopic.value)
          : 'Daily Life';
      baseHeader = OllamaPromptBuilder.buildConversationSystemHeader(
        now: now,
        topic: topic,
        personality: session?.selectedPersonality.value.label,
        style: session?.selectedConversationStyle.value.label,
        goal: 'Fluency & Confidence',
        correctionMode: session?.selectedCorrectionMode.value.label,
        responseStyle: session?.selectedResponseStyle.value.label,
        difficulty: session?.englishDifficulty.value.label,
        language: session?.selectedDialect.value.label,
      );
    } else {
      final skills = <String>[
        ...?session?.selectedTechnicalSkills,
        ...?session?.selectedSoftSkills,
      ];
      final langLabel = _resolveInterviewLanguage(detectedLanguageCode);
      baseHeader = OllamaPromptBuilder.buildInterviewSystemHeader(
        now: now,
        type: session?.selectedInterviewType.value.label,
        eduCourse: session?.selectedEducation.value,
        role: session?.targetJobRole.value,
        company: session?.targetCompanyController.text.trim(),
        experience: 'Fresher',
        skills: skills,
        difficulty: session?.mockDifficulty.value.label,
        language: langLabel,
      );
    }

    return OllamaPromptBuilder.appendQuestionLedger(baseHeader, transcriptHistory);
  }

  String _resolveInterviewLanguage(String? detectedLanguageCode) {
    switch (detectedLanguageCode?.toLowerCase().trim()) {
      case 'hi':
        return 'Hindi';
      case 'gu':
        return 'Gujarati';
      default:
        return 'English';
    }
  }

  List<String> _focusCandidatesForSession(SessionController? session) {
    if (session == null) return const [];
    if (session.selectedModule.value == PracticeModule.englishConversation) {
      final topic = session.isCustomTopic &&
              session.customTopicController.text.trim().isNotEmpty
          ? session.customTopicController.text.trim()
          : session.selectedTopic.value;
      return [
        topic,
        'a personal experience related to $topic',
        'challenges and lessons learned in $topic',
        'future plans or goals around $topic',
      ];
    }
    return <String>[
      ...session.selectedTechnicalSkills,
      ...session.selectedSoftSkills,
      'a past project architecture trade-off',
      'debugging a difficult production issue',
    ];
  }

  /// Generates the next AI response in a mock interview or English practice session,
  /// optionally streaming complete sentences to [onSentence] as tokens arrive.
  ///
  /// Includes Option A anti-repetition protections:
  /// - Refusal/skip input detection with an explicit pivot focus.
  /// - Post-generation similarity check against all prior turns with a single retry.
  Future<String> generateSessionReply({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    String? detectedLanguageCode,
    void Function(String sentence)? onSentence,
    void Function()? onResetStream,
  }) async {
    final session = sessionController ??
        (Get.isRegistered<SessionController>()
            ? Get.find<SessionController>()
            : null);

    var systemPrompt = buildLiveSystemPrompt(
      transcriptHistory: transcriptHistory,
      sessionController: session,
      detectedLanguageCode: detectedLanguageCode,
    );

    final focusCandidates = _focusCandidatesForSession(session);
    final nextUnusedFocus = OllamaPromptBuilder.pickNextUnusedFocus(
      focusCandidates,
      transcriptHistory,
    );

    if (OllamaPromptBuilder.isRefusalOrSkipInput(userInput)) {
      systemPrompt =
          '$systemPrompt\nUser declined or skipped the previous question. Briefly accept without repeating the same question and switch to a different topic/skill: $nextUnusedFocus.';
    }

    final messages = OllamaPromptBuilder.buildSlidingWindowMessages(
      transcriptHistory,
      maxTurns: OllamaPromptBuilder.maxHistoryTurns,
      currentUserInput: userInput,
    );

    if (_isTestEnv && !allowNetworkInTest) {
      const mockReply =
          'That is a clear explanation. How would you handle edge cases in production?';
      onSentence?.call('That is a clear explanation.');
      onSentence?.call('How would you handle edge cases in production?');
      return mockReply;
    }

    if (activeProvider.value == AiProvider.ollama && onSentence != null) {
      if (!isConfigured) {
        throw const AiException(
          'Ollama is not configured. Please set the Base URL and Model in Settings.',
          provider: AiProvider.ollama,
        );
      }

      isGenerating.value = true;
      lastErrorMessage.value = null;
      try {
        final formattedMessages = <Map<String, String>>[
          {'role': 'system', 'content': systemPrompt},
          ...messages,
        ];
        var reply = await _streamOllamaChat(
          formattedMessages,
          onSentence: onSentence,
        );

        final matchedDup = OllamaPromptBuilder.findDuplicateAskedQuestion(
          reply,
          transcriptHistory,
        );
        if (matchedDup != null && reply.isNotEmpty) {
          debugPrint(
              '[AiService] Detected repeated question ("$matchedDup"). Retrying once with topic pivot ($nextUnusedFocus).');
          onResetStream?.call();
          final retrySystemPrompt =
              '$systemPrompt\nCRITICAL: You just repeated "$matchedDup". Ask ONE completely different question about $nextUnusedFocus instead.';
          final retryMessages = <Map<String, String>>[
            {'role': 'system', 'content': retrySystemPrompt},
            ...messages,
          ];
          final retried = await _streamOllamaChat(
            retryMessages,
            onSentence: onSentence,
            temperature: 0.75,
            repeatPenalty: 1.25,
          );
          if (retried.trim().isNotEmpty) {
            reply = retried;
          }
        }
        return reply;
      } on DioException catch (e) {
        if (e.type == DioExceptionType.cancel) {
          return '';
        }
        final msg = _formatDioError(e, AiProvider.ollama, currentBaseUrl);
        lastErrorMessage.value = msg;
        throw AiException(
          msg,
          statusCode: e.response?.statusCode,
          provider: AiProvider.ollama,
        );
      } catch (e) {
        final msg = 'AI Request failed: $e';
        lastErrorMessage.value = msg;
        throw AiException(msg, provider: AiProvider.ollama);
      } finally {
        isGenerating.value = false;
      }
    }

    var rawReply = await sendChatMessage(
      messages: messages,
      systemPrompt: systemPrompt,
      temperature: 0.6,
      maxTokens: 110,
      ollamaOptions: const {
        'temperature': 0.6,
        'top_p': 0.9,
        'repeat_penalty': 1.15,
        'num_ctx': 2048,
        'num_predict': 110,
      },
    );
    var sanitized = OllamaPromptBuilder.sanitizeModelReply(rawReply);

    final matchedDup = OllamaPromptBuilder.findDuplicateAskedQuestion(
      sanitized,
      transcriptHistory,
    );
    if (matchedDup != null && sanitized.isNotEmpty) {
      final retrySystemPrompt =
          '$systemPrompt\nCRITICAL: You just repeated "$matchedDup". Ask ONE completely different question about $nextUnusedFocus instead.';
      final retriedRaw = await sendChatMessage(
        messages: messages,
        systemPrompt: retrySystemPrompt,
        temperature: 0.75,
        maxTokens: 110,
        ollamaOptions: const {
          'temperature': 0.75,
          'top_p': 0.9,
          'repeat_penalty': 1.25,
          'num_ctx': 2048,
          'num_predict': 110,
        },
      );
      final retriedSanitized =
          OllamaPromptBuilder.sanitizeModelReply(retriedRaw);
      if (retriedSanitized.isNotEmpty) {
        sanitized = retriedSanitized;
      }
    }

    if (sanitized.isNotEmpty && onSentence != null) {
      final buf = OllamaSentenceStreamBuffer();
      for (final s in buf.addChunk(sanitized)) {
        onSentence(s);
      }
      final rem = buf.flushRemainder();
      if (rem != null) onSentence(rem);
    }
    return sanitized;
  }

  /// Generates the opening interview/conversation question matching the selected mode and persona,
  /// optionally streaming complete sentences to [onSentence] as tokens arrive.
  Future<String> generateInitialQuestion({
    required PracticeModule module,
    String? role,
    String? topic,
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
    InterviewType? interviewType,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
    String? targetCompany,
    String? education,
    String? personality,
    String? dialect,
    String? conversationStyle,
    String? correctionMode,
    String? responseStyle,
    String? experience,
    String? goal,
    void Function(String sentence)? onSentence,
  }) async {
    final isEnglish = module == PracticeModule.englishConversation;
    final systemPrompt = isEnglish
        ? OllamaPromptBuilder.buildConversationSystemHeader(
            topic: topic,
            personality: personality,
            style: conversationStyle,
            goal: goal,
            correctionMode: correctionMode,
            responseStyle: responseStyle,
            difficulty: difficulty.label,
            language: dialect,
          )
        : OllamaPromptBuilder.buildInterviewSystemHeader(
            type: interviewType?.label,
            eduCourse: education,
            role: role,
            company: targetCompany,
            experience: experience,
            skills: [...technicalSkills, ...softSkills],
            difficulty: difficulty.label,
            language: dialect ?? 'English',
          );

    if (isConfigured && (!_isTestEnv || allowNetworkInTest)) {
      try {
        final triggerMessages = <Map<String, String>>[
          {'role': 'user', 'content': 'Start the session.'},
        ];

        String reply;
        if (activeProvider.value == AiProvider.ollama && onSentence != null) {
          isGenerating.value = true;
          lastErrorMessage.value = null;
          try {
            reply = await _streamOllamaChat(
              [
                {'role': 'system', 'content': systemPrompt},
                ...triggerMessages,
              ],
              onSentence: onSentence,
            );
          } finally {
            isGenerating.value = false;
          }
        } else {
          final raw = await sendChatMessage(
            messages: triggerMessages,
            systemPrompt: systemPrompt,
            temperature: 0.6,
            maxTokens: 110,
            ollamaOptions: const {
              'temperature': 0.6,
              'top_p': 0.9,
              'repeat_penalty': 1.15,
              'num_ctx': 2048,
              'num_predict': 110,
            },
          );
          reply = OllamaPromptBuilder.sanitizeModelReply(raw);
          if (reply.isNotEmpty && onSentence != null) {
            final buf = OllamaSentenceStreamBuffer();
            for (final s in buf.addChunk(reply)) {
              onSentence(s);
            }
            final rem = buf.flushRemainder();
            if (rem != null) onSentence(rem);
          }
        }

        if (reply.trim().isNotEmpty) {
          return reply.trim();
        }
      } catch (e) {
        debugPrint('[AiService] Note generating initial question via API: $e');
      }
    }

    // High-quality contextual fallback opening questions with deterministic greeting
    final greeting = OllamaPromptBuilder.computeTimeOfDayGreeting();
    String fallback;
    if (isEnglish) {
      final actualTopic = (topic != null && topic.isNotEmpty) ? topic : 'Daily Life';
      fallback = switch (actualTopic.toLowerCase()) {
        'college life' => '$greeting! Welcome to our English conversation session. How has your college experience been so far?',
        'travel' => '$greeting! It is great to practice with you today. Have you traveled to any memorable places recently?',
        'technology' => '$greeting! Technology is advancing at an amazing pace. What recent tech trend has caught your attention the most?',
        'job & career' => '$greeting! Today let us talk about your professional aspirations. What career path are you most passionate about pursuing?',
        'business' => '$greeting! Let us practice professional business communication. What do you think makes a company truly successful?',
        'interview' => '$greeting! Preparing for interviews is a great way to boost speaking confidence. Could you introduce yourself and share your proudest achievement?',
        _ => '$greeting! I am your English conversation coach today. How has your day been going so far?',
      };
    } else {
      final actualRole = (role != null && role.isNotEmpty) ? role : 'Software Engineer';
      final companyPart = (targetCompany != null && targetCompany.isNotEmpty) ? ' at $targetCompany' : '';
      final skillsPart = technicalSkills.isNotEmpty ? technicalSkills.join(' and ') : 'software engineering';

      fallback = switch (interviewType ?? InterviewType.technical) {
        InterviewType.hr => '$greeting! Welcome to your HR interview for the $actualRole position$companyPart. To begin, could you introduce yourself and share what motivated you to pursue this role?',
        InterviewType.nonTechnical => '$greeting! Welcome to your evaluation for the $actualRole position$companyPart. How do you usually approach complex team challenges?',
        InterviewType.internshipPlacement => '$greeting! Welcome to your placement interview for the $actualRole position$companyPart. Could you walk me through one of your key projects in $skillsPart?',
        _ => '$greeting! Welcome to your technical interview for the $actualRole position$companyPart. To get started, could you walk me through your experience with $skillsPart?',
      };
    }

    final sanitizedFallback = OllamaPromptBuilder.sanitizeModelReply(fallback);
    if (onSentence != null && sanitizedFallback.isNotEmpty) {
      final buf = OllamaSentenceStreamBuffer();
      for (final s in buf.addChunk(sanitizedFallback)) {
        onSentence(s);
      }
      final rem = buf.flushRemainder();
      if (rem != null) onSentence(rem);
    }
    return sanitizedFallback;
  }

  /// Generates a comprehensive AI evaluation from the complete session transcript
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
    String? personality,
    String? conversationStyle,
    String? goal,
    String? dialect,
  }) async {
    final userMessages = transcriptHistory.where((m) => !m.isAi).toList();
    if (userMessages.isEmpty) {
      return TranscriptEvaluator.evaluate(
        transcriptHistory: transcriptHistory,
        module: module,
        role: role,
        topic: topic,
        difficulty: difficulty,
        interviewType: interviewType,
        technicalSkills: technicalSkills,
        softSkills: softSkills,
        targetCompany: targetCompany,
        education: education,
      );
    }

    if (isConfigured && (!_isTestEnv || allowNetworkInTest)) {
      try {
        final systemPrompt = OllamaPromptBuilder.buildEvaluationSystemHeader(
          module: module,
          role: role,
          interviewType: interviewType?.label,
          company: targetCompany,
          topic: topic,
          personality: personality,
          style: conversationStyle,
          goal: goal,
          difficulty: difficulty.label,
          language: dialect,
        );

        final userPrompt =
            OllamaPromptBuilder.buildEvaluationUserContent(transcriptHistory);

        final rawReply = await sendChatMessage(
          messages: [
            {'role': 'user', 'content': userPrompt},
          ],
          systemPrompt: systemPrompt,
          temperature: 0.2,
          maxTokens: 550,
          format: 'json',
          ollamaOptions: const {
            'temperature': 0.2,
            'repeat_penalty': 1.15,
            'num_ctx': 2048,
            'num_predict': 550,
          },
        );

        final parsed = parseEvaluationJson(rawReply, module);
        if (parsed != null) {
          return parsed;
        }
      } catch (e) {
        debugPrint('[AiService] Note evaluating session via AI API: $e. Falling back to TranscriptEvaluator.');
      }
    }

    return TranscriptEvaluator.evaluate(
      transcriptHistory: transcriptHistory,
      module: module,
      role: role,
      topic: topic,
      difficulty: difficulty,
      interviewType: interviewType,
      technicalSkills: technicalSkills,
      softSkills: softSkills,
      targetCompany: targetCompany,
      education: education,
    );
  }

  /// Parses flat JSON evaluation responses (with 11 decimal scores + `summary`
  /// + categorized `feedback` items) as well as legacy nested `metrics` JSON.
  SessionEvaluationResult? parseEvaluationJson(
    String rawText,
    PracticeModule module,
  ) {
    try {
      var cleaned = rawText.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').trim();
      final codeBlockMatch = RegExp(r'```(?:json)?\s*([\s\S]*?)\s*```').firstMatch(cleaned);
      if (codeBlockMatch != null && codeBlockMatch.group(1) != null) {
        cleaned = codeBlockMatch.group(1)!.trim();
      }

      final startIdx = cleaned.indexOf('{');
      final endIdx = cleaned.lastIndexOf('}');
      if (startIdx != -1 && endIdx != -1 && endIdx > startIdx) {
        cleaned = cleaned.substring(startIdx, endIdx + 1);
      }

      final Map<String, dynamic> data = jsonDecode(cleaned) as Map<String, dynamic>;

      // 1. Parse all 11 decimal scores with safe numeric fallbacks to overall_score
      final decimalScores = EvaluationScoreColumns.normalizeScores(data, module);
      final overallDouble = decimalScores['overall_score'] ?? 75.0;
      final overallScore = overallDouble.round().clamp(0, 100);
      final overallGrade = data['overall_grade']?.toString().trim().isNotEmpty == true
          ? data['overall_grade'].toString().trim()
          : _gradeForScore(overallScore);
      final summary = data['summary']?.toString().trim() ?? '';

      // 2. Build FeedbackMetric list for UI from flat score columns (or legacy metrics array)
      final metrics = <FeedbackMetric>[];
      final titleMap = EvaluationScoreColumns.titleMapForModule(module);
      final hasFlatSubScores =
          titleMap.keys.any((key) => data.containsKey(key));

      if (hasFlatSubScores || data['metrics'] is! List) {
        for (final entry in titleMap.entries) {
          final scoreVal = (decimalScores[entry.key] ?? overallDouble)
              .round()
              .clamp(0, 100);
          metrics.add(FeedbackMetric(
            title: entry.value,
            score: scoreVal,
            icon: FeedbackMetric.iconForTitle(entry.value),
            status: _statusForScore(scoreVal),
          ));
        }
      } else {
        final rawMetrics = data['metrics'] as List;
        for (final item in rawMetrics) {
          if (item is Map) {
            final title = item['title']?.toString() ?? '';
            final score =
                (item['score'] as num?)?.toInt().clamp(0, 100) ?? overallScore;
            final status = item['status']?.toString() ?? _statusForScore(score);
            metrics.add(FeedbackMetric(
              title: title,
              score: score,
              icon: FeedbackMetric.iconForTitle(title),
              status: status,
            ));
          }
        }
        // Populate decimalScores from legacy metrics if missing
        for (final entry in titleMap.entries) {
          final match = metrics.where(
              (m) => m.title.toLowerCase().trim() == entry.value.toLowerCase().trim());
          if (match.isNotEmpty) {
            decimalScores[entry.key] = match.first.score.toDouble();
          }
        }
      }

      if (metrics.isEmpty) return null;

      // 3. Parse categorized feedback items (`feedback`: [{feedback_type, title, description}])
      final feedbackEntries = <ReviewFeedbackEntry>[];
      final strengths = <String>[];
      final areas = <String>[];
      final tips = <String>[];

      final rawFeedback = data['feedback'];
      if (rawFeedback is List) {
        for (final item in rawFeedback) {
          if (item is! Map) continue;
          final type = ReviewFeedbackEntry.normalizeFeedbackType(
            item['feedback_type']?.toString() ?? item['type']?.toString(),
          );
          final title = item['title']?.toString().trim() ?? '';
          final desc = item['description']?.toString().trim() ?? '';
          if (title.isEmpty && desc.isEmpty) continue;

          feedbackEntries.add(ReviewFeedbackEntry(
            feedbackType: type,
            title: title.isNotEmpty ? title : type,
            description: desc.isNotEmpty ? desc : title,
          ));

          final displayLine = (title.isNotEmpty && desc.isNotEmpty)
              ? '$title: $desc'
              : (desc.isNotEmpty ? desc : title);
          if (type == 'Strength') {
            strengths.add(displayLine);
          } else if (type == 'Improvement') {
            areas.add(displayLine);
          } else {
            tips.add(displayLine);
          }
        }
      }

      // Fallback to legacy string arrays if `feedback` array wasn't returned
      if (strengths.isEmpty && data['key_strengths'] is List) {
        for (final e in (data['key_strengths'] as List)) {
          final s = e.toString().trim();
          if (s.isNotEmpty) {
            strengths.add(s);
            feedbackEntries.add(ReviewFeedbackEntry(
              feedbackType: 'Strength',
              title: 'Strength',
              description: s,
            ));
          }
        }
      }
      if (areas.isEmpty && data['areas_to_improve'] is List) {
        for (final e in (data['areas_to_improve'] as List)) {
          final s = e.toString().trim();
          if (s.isNotEmpty) {
            areas.add(s);
            feedbackEntries.add(ReviewFeedbackEntry(
              feedbackType: 'Improvement',
              title: 'Area to Improve',
              description: s,
            ));
          }
        }
      }
      if (tips.isEmpty && data['improvement_tips'] is List) {
        for (final e in (data['improvement_tips'] as List)) {
          final s = e.toString().trim();
          if (s.isNotEmpty) {
            tips.add(s);
            feedbackEntries.add(ReviewFeedbackEntry(
              feedbackType: 'Tip',
              title: 'Practice Tip',
              description: s,
            ));
          }
        }
      }

      return SessionEvaluationResult(
        overallScore: overallScore,
        overallGrade: overallGrade,
        summary: summary,
        metrics: metrics,
        keyStrengths: strengths,
        areasToImprove: areas,
        improvementTips: tips,
        decimalScores: decimalScores,
        feedbackItems: feedbackEntries,
      );
    } catch (e) {
      debugPrint('[AiService] Error parsing AI evaluation JSON: $e');
      return null;
    }
  }

  String _statusForScore(int score) {
    if (score >= 88) return 'Excellent';
    if (score >= 80) return 'Strong';
    if (score >= 65) return 'Good';
    return 'Needs Focus';
  }

  String _gradeForScore(int score) {
    if (score >= 88) return 'Outstanding';
    if (score >= 80) return 'Ready for Next Round';
    if (score >= 68) return 'Good Potential';
    return 'Needs Preparation';
  }
}
