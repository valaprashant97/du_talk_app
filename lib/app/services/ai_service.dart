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
import 'package:flutter/foundation.dart'
    show debugPrint, kIsWeb, visibleForTesting;
import 'package:flutter/material.dart' show IconData, Icons;
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path/path.dart' as p;
import '../ai/prompts/english_prompt_builder.dart';
import '../ai/prompts/interview_prompt_builder.dart';
import '../ai/agents/english_partner_agent.dart';
import '../ai/agents/evaluation_report_parser.dart';
import '../ai/agents/interview_agent.dart';
import '../ai/ai_client.dart';
import '../ai/configs/english_config.dart';
import '../ai/configs/interview_config.dart';
import '../ai/conversation_agent.dart';
import '../core/utils/secure_storage_util.dart';
import '../core/utils/text_sanitizer.dart';
import '../data/database/app_database.dart';
import '../data/enums/ai_provider.dart';
import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import '../modules/profile/controllers/profile_controller.dart';
import '../modules/session/controllers/session_controller.dart';
import 'prompt_templates.dart';
import 'transcript_evaluator.dart'
    show SessionEvaluationResult, TranscriptEvaluator;

/// Result returned from testing an AI Provider connection.
class AiConnectionResult {
  final bool isSuccess;
  final bool isServerReachable;
  final bool isModelAvailable;
  final String message;
  final int? latencyMs;
  final List<String> availableModels;

  const AiConnectionResult({
    required this.isSuccess,
    bool? isServerReachable,
    bool? isModelAvailable,
    required this.message,
    this.latencyMs,
    this.availableModels = const [],
  })  : isServerReachable = isServerReachable ?? isSuccess,
        isModelAvailable = isModelAvailable ?? isSuccess;

  factory AiConnectionResult.success({
    required String message,
    int? latencyMs,
    List<String> models = const [],
  }) {
    return AiConnectionResult(
      isSuccess: true,
      isServerReachable: true,
      isModelAvailable: true,
      message: message,
      latencyMs: latencyMs,
      availableModels: models,
    );
  }

  factory AiConnectionResult.partial({
    required String message,
    int? latencyMs,
    List<String> models = const [],
  }) {
    return AiConnectionResult(
      isSuccess: false,
      isServerReachable: true,
      isModelAvailable: false,
      message: message,
      latencyMs: latencyMs,
      availableModels: models,
    );
  }

  factory AiConnectionResult.failure(
    String message, {
    bool isServerReachable = false,
  }) {
    return AiConnectionResult(
      isSuccess: false,
      isServerReachable: isServerReachable,
      isModelAvailable: false,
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
  late AiClient _client;

  AiService({Dio? customDio})
    : _dio =
          customDio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 45),
              sendTimeout: const Duration(seconds: 10),
            ),
          ) {
    _client = AiClient(
      dio: _dio,
      configProvider: _buildEndpointConfig,
    );
  }

  Dio get dio => _dio;
  AiClient get client => _client;
  void setDio(Dio d) {
    _dio = d;
    _client = AiClient(
      dio: _dio,
      configProvider: _buildEndpointConfig,
    );
  }

  AiEndpointConfig _buildEndpointConfig() {
    if (activeProvider.value == AiProvider.ollama) {
      return AiEndpointConfig(
        provider: AiProvider.ollama,
        baseUrl: ollamaBaseUrl.value,
        model: ollamaModel.value,
        reportModel: ollamaEvalModel.value,
        apiKey: ollamaApiKey.value,
      );
    }
    return AiEndpointConfig(
      provider: AiProvider.openRouter,
      baseUrl: openRouterBaseUrl.value,
      model: openRouterModel.value,
      reportModel: openRouterEvalModel.value,
      apiKey: openRouterApiKey.value,
    );
  }

  GetStorage? _storage;
  final Map<String, dynamic> _inMemoryStorage = {};

  // Storage keys
  static const String _keyActiveProvider = 'ai_active_provider';
  static const String _keyOllamaBaseUrl = 'ai_ollama_base_url';
  static const String _keyOllamaModel = 'ai_ollama_model';
  static const String _keyOllamaEvalModel = 'ai_ollama_eval_model';
  static const String _keyOllamaApiKeyEnc = 'ai_ollama_api_key_enc';
  static const String _keyOpenRouterBaseUrl = 'ai_openrouter_base_url';
  static const String _keyOpenRouterModel = 'ai_openrouter_model';
  static const String _keyOpenRouterEvalModel = 'ai_openrouter_eval_model';
  static const String _keyOpenRouterApiKeyEnc = 'ai_openrouter_api_key_enc';

  // Reactive state
  final Rx<AiProvider> activeProvider = AiProvider.ollama.obs;

  // Ollama configuration
  final RxString ollamaBaseUrl = 'http://localhost:11434'.obs;
  final RxString ollamaModel = ''.obs;
  final RxString ollamaEvalModel = ''.obs;
  final RxString ollamaApiKey = ''.obs;

  // OpenRouter configuration
  final RxString openRouterBaseUrl = 'https://openrouter.ai/api/v1'.obs;
  final RxString openRouterModel = 'google/gemma-4-26b-a4b-it:free'.obs;
  final RxString openRouterEvalModel = ''.obs;
  final RxString openRouterApiKey = ''.obs;

  // Status & discovery observables
  final RxBool isTestingConnection = false.obs;
  final RxBool isFetchingModels = false.obs;
  final RxBool isGenerating = false.obs;
  final RxnString lastConnectionStatus = RxnString();
  final RxnBool lastConnectionSuccess = RxnBool();
  final RxnBool lastServerConnected = RxnBool();
  final RxnBool lastModelAvailable = RxnBool();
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
    if (!_isTestEnv &&
        activeProvider.value == AiProvider.ollama &&
        ollamaBaseUrl.value.trim().isNotEmpty) {
      unawaited(
        fetchAvailableModels(provider: AiProvider.ollama)
            .catchError((_) => <String>[]),
      );
    }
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

      final oEvalModel = _read<String>(_keyOllamaEvalModel);
      if (oEvalModel != null && oEvalModel.isNotEmpty) {
        ollamaEvalModel.value = oEvalModel;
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

      final orEvalModel = _read<String>(_keyOpenRouterEvalModel);
      if (orEvalModel != null && orEvalModel.isNotEmpty) {
        openRouterEvalModel.value = orEvalModel;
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

      final oEvalModel = await dao.getSetting(_keyOllamaEvalModel);
      if (oEvalModel != null && oEvalModel.isNotEmpty) {
        ollamaEvalModel.value = oEvalModel;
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

      final orEvalModel = await dao.getSetting(_keyOpenRouterEvalModel);
      if (orEvalModel != null && orEvalModel.isNotEmpty) {
        openRouterEvalModel.value = orEvalModel;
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
    lastServerConnected.value = null;
    lastModelAvailable.value = null;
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
    lastServerConnected.value = null;
    lastModelAvailable.value = null;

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
        availableOllamaModels.assignAll(models);

        final trimmedTarget = targetModel.trim();
        final exactMatch = trimmedTarget.isEmpty
            ? null
            : _findExactOllamaModel(trimmedTarget, models);

        final AiConnectionResult result;
        if (models.isEmpty) {
          final pullTarget =
              trimmedTarget.isNotEmpty ? trimmedTarget : 'llama3.2:1b';
          result = AiConnectionResult.partial(
            message:
                'Connected to Ollama, but no models are installed. Run `ollama pull $pullTarget` and click Refresh.',
            latencyMs: stopwatch.elapsedMilliseconds,
            models: models,
          );
        } else if (trimmedTarget.isEmpty) {
          result = AiConnectionResult.partial(
            message:
                'Connected to Ollama (${models.length} model(s) installed), but no model is selected. Select an installed model below.',
            latencyMs: stopwatch.elapsedMilliseconds,
            models: models,
          );
        } else if (exactMatch == null) {
          final preview = models.take(5).join(', ');
          result = AiConnectionResult.partial(
            message:
                'Connected to Ollama, but model "$trimmedTarget" is not installed. Available: $preview. Run `ollama pull $trimmedTarget` or select an installed model.',
            latencyMs: stopwatch.elapsedMilliseconds,
            models: models,
          );
        } else {
          if (exactMatch != ollamaModel.value &&
              targetProvider == activeProvider.value) {
            ollamaModel.value = exactMatch;
            _saveSettings();
          }
          result = AiConnectionResult.success(
            message:
                'Connected to Ollama. Model "$exactMatch" is installed and ready',
            latencyMs: stopwatch.elapsedMilliseconds,
            models: models,
          );
        }

        lastConnectionStatus.value = result.message;
        lastConnectionSuccess.value = result.isSuccess;
        lastServerConnected.value = result.isServerReachable;
        lastModelAvailable.value = result.isModelAvailable;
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
              'Connected to OpenRouter (${models.length} models accessible)',
          latencyMs: stopwatch.elapsedMilliseconds,
          models: models,
        );
        lastConnectionStatus.value = result.message;
        lastConnectionSuccess.value = true;
        lastServerConnected.value = true;
        lastModelAvailable.value = true;
        return result;
      }
    } on AiException catch (e) {
      lastConnectionStatus.value = e.message;
      lastConnectionSuccess.value = false;
      lastServerConnected.value = false;
      lastModelAvailable.value = false;
      return AiConnectionResult.failure(e.message);
    } on DioException catch (e) {
      final friendlyMsg = _formatDioError(e, targetProvider, targetUrl);
      lastConnectionStatus.value = friendlyMsg;
      lastConnectionSuccess.value = false;
      lastServerConnected.value = false;
      lastModelAvailable.value = false;
      return AiConnectionResult.failure(friendlyMsg);
    } catch (e) {
      final msg = 'Connection error: $e';
      lastConnectionStatus.value = msg;
      lastConnectionSuccess.value = false;
      lastServerConnected.value = false;
      lastModelAvailable.value = false;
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
        suggestion: provider == AiProvider.ollama
            ? 'Open Settings, refresh installed Ollama models, and select an available model (or install one via `ollama pull llama3.2:1b`).'
            : 'Please select a model in Settings before starting a session.',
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
        availableOllamaModels.assignAll(models);
        if (models.isEmpty) {
          return AiVerificationResult.failure(
            providerName: 'Ollama',
            modelName: model,
            failureReason: AiVerificationFailureReason.modelUnreachable,
            errorMessage: 'Ollama is connected, but no models are installed.',
            suggestion:
                'Install $model with `ollama pull $model` and click Refresh in Settings.',
          );
        }

        final exactMatch = _findExactOllamaModel(model, models);
        if (exactMatch == null) {
          final availablePreview = models.take(5).join(', ');
          return AiVerificationResult.failure(
            providerName: 'Ollama',
            modelName: model,
            failureReason: AiVerificationFailureReason.modelUnreachable,
            errorMessage: 'Model "$model" is not installed in Ollama.',
            suggestion:
                'Run `ollama pull $model` or select an available model in Settings ($availablePreview).',
          );
        }

        if (exactMatch != ollamaModel.value) {
          ollamaModel.value = exactMatch;
          _saveSettings();
        }

        return AiVerificationResult.success(
          providerName: 'Ollama',
          modelName: exactMatch,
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
        if (models.isNotEmpty) {
          final current = ollamaModel.value.trim();
          if (current.isEmpty) {
            ollamaModel.value = models.first;
            _saveSettings();
          } else {
            final exact = _findExactOllamaModel(current, models);
            if (exact != null && exact != ollamaModel.value) {
              ollamaModel.value = exact;
              _saveSettings();
            }
          }
        }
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

  /// Matches [targetModel] strictly against [installedModels] preserving the
  /// exact tag returned by Ollama's `/api/tags`.
  String? _findExactOllamaModel(
    String targetModel,
    List<String> installedModels,
  ) {
    final trimmed = targetModel.trim();
    if (trimmed.isEmpty) return null;
    for (final m in installedModels) {
      if (m.trim() == trimmed) return m.trim();
    }
    final targetLower = trimmed.toLowerCase();
    for (final m in installedModels) {
      if (m.trim().toLowerCase() == targetLower) return m.trim();
    }
    return null;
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
          final seen = <String>{};
          final parsed = <String>[];
          for (final item in rawModels) {
            if (item is Map) {
              final rawName = (item['name'] ?? item['model'])?.toString().trim() ?? '';
              if (rawName.isNotEmpty && seen.add(rawName)) {
                parsed.add(rawName);
              }
            }
          }
          return parsed;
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

  @visibleForTesting
  List<String> buildOpenRouterCandidateModels(String primaryModel) =>
      AiClient.buildOpenRouterCandidateModels(primaryModel);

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

  // --- Core Chat Generation (delegated to shared AiClient) ---

  /// Creates an isolated [ConversationAgent] for the active practice module,
  /// ensuring separate prompts, configs, and memory per module while pulling
  /// ONLY the student's name from [ProfileController].
  ConversationAgent createConversationAgent({
    SessionController? sessionController,
    String? candidateName,
    int totalTargetTurns = 8,
    String? sessionCacheKey,
  }) {
    final session = sessionController ??
        (Get.isRegistered<SessionController>()
            ? Get.find<SessionController>()
            : null);

    // Privacy rule: ONLY the student's name is read from ProfileController.
    final resolvedName = candidateName ??
        (Get.isRegistered<ProfileController>()
            ? Get.find<ProfileController>().fullName
            : null);

    final isEnglish =
        session?.selectedModule.value == PracticeModule.englishConversation;

    if (isEnglish) {
      return EnglishPartnerAgent(
        aiClient: _client,
        config: EnglishConfig.fromSession(session, learnerName: resolvedName),
        sessionCacheKey: sessionCacheKey,
      );
    }

    return InterviewAgent(
      aiClient: _client,
      config: InterviewConfig.fromSession(
        session,
        candidateName: resolvedName,
        totalTargetTurns: totalTargetTurns,
      ),
      sessionCacheKey: sessionCacheKey,
    );
  }

  Future<String> sendChatMessage({
    required List<Map<String, String>> messages,
    String? systemPrompt,
    double? temperature,
    int? maxTokens,
    List<String>? stop,
    bool sanitizeOutput = true,
    bool enforceSentenceLimit = true,
    bool disableReasoning = true,
    bool isReportCall = false,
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
      var rawResult = await _client.completeChat(
        AiChatRequest(
          systemPrompt: systemPrompt ?? '',
          messages: messages,
          temperature: temperature ?? PromptTemplates.conversationTemperature,
          maxTokens: maxTokens ?? PromptTemplates.conversationMaxTokens,
          stop: stop ?? PromptTemplates.conversationStopSequences,
          disableReasoning: disableReasoning,
          isReportCall: isReportCall,
          receiveTimeout: isReportCall
              ? const Duration(seconds: 45)
              : const Duration(seconds: 22),
        ),
      );

      // Silent single retry if the model emitted unresolved template placeholders
      if (sanitizeOutput && TextSanitizer.hasPlaceholderPattern(rawResult)) {
        debugPrint(
          '[AiService] Detected placeholder pattern in raw response; retrying once silently.',
        );
        try {
          final retriedRaw = await _client.completeChat(
            AiChatRequest(
              systemPrompt: systemPrompt ?? '',
              messages: [
                ...messages,
                {'role': 'assistant', 'content': rawResult},
                {
                  'role': 'user',
                  'content': PromptTemplates.placeholderRetryInstruction,
                },
              ],
              temperature: temperature ?? PromptTemplates.conversationTemperature,
              maxTokens: maxTokens ?? PromptTemplates.conversationMaxTokens,
              stop: stop ?? PromptTemplates.conversationStopSequences,
              disableReasoning: disableReasoning,
            ),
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
          : AiClient.stripThinkBlocks(rawResult);
      if (cleaned.isEmpty) {
        throw AiException('AI model "$model" returned an empty response.');
      }
      return cleaned;
    } on AiClientException catch (e) {
      lastErrorMessage.value = e.message;
      throw AiException(
        e.message,
        statusCode: e.statusCode,
        provider: e.provider ?? activeProvider.value,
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

  /// Streams raw AI text deltas from Ollama or OpenRouter via [AiClient].
  Stream<String> streamChatMessage({
    required List<Map<String, String>> messages,
    String? systemPrompt,
    double? temperature,
    int? maxTokens,
    List<String>? stop,
    AiCancellationHandle? cancelHandle,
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
      await for (final chunk in _client.streamChat(
        AiChatRequest(
          systemPrompt: systemPrompt ?? '',
          messages: messages,
          temperature: temperature ?? PromptTemplates.conversationTemperature,
          maxTokens: maxTokens ?? PromptTemplates.conversationMaxTokens,
          stop: stop ?? PromptTemplates.conversationStopSequences,
          disableReasoning: true,
        ),
        cancelHandle: cancelHandle,
      )) {
        yield chunk;
      }
    } on AiClientException catch (e) {
      lastErrorMessage.value = e.message;
      throw AiException(
        e.message,
        statusCode: e.statusCode,
        provider: e.provider ?? activeProvider.value,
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

  String _formatDioError(
    DioException e,
    AiProvider provider,
    String baseUrl, {
    String? serverMsgOverride,
  }) =>
      AiClient.formatDioError(
        e,
        provider,
        baseUrl,
        serverMsgOverride: serverMsgOverride,
      );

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
    final agent = createConversationAgent(
      sessionController: sessionController,
      totalTargetTurns: totalTarget,
    );
    if (transcriptHistory.isNotEmpty) {
      agent.loadTranscript(transcriptHistory);
    }

    if (agent is EnglishPartnerAgent) {
      agent.memory.recordUserTurn(userInput);
      return (
        systemPrompt: const EnglishPromptBuilder().buildSystemPrompt(
          agent.config,
          agent.memory,
          currentUserInput: userInput,
        ),
        messages: agent.memory.buildRecentMessages(userInput),
        stop: PromptTemplates.conversationStopSequences,
      );
    }

    final interviewAgent = agent as InterviewAgent;
    if (transcriptHistory.isNotEmpty) {
      interviewAgent.memory.recordUserTurn(userInput);
    }
    return (
      systemPrompt: const InterviewPromptBuilder().buildSystemPrompt(
        interviewAgent.config,
        interviewAgent.memory,
      ),
      messages: transcriptHistory.isEmpty
          ? [
              {'role': 'user', 'content': userInput},
            ]
          : interviewAgent.memory.buildRecentMessages(userInput),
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

    final session = sessionController ??
        (Get.isRegistered<SessionController>()
            ? Get.find<SessionController>()
            : null);

    final resolvedName = candidateName ??
        (Get.isRegistered<ProfileController>()
            ? Get.find<ProfileController>().fullName
            : null);

    final topic = (session?.isCustomTopic == true &&
            session?.customTopicController.text.trim().isNotEmpty == true)
        ? session!.customTopicController.text.trim()
        : session?.selectedTopic.value;

    final triggerPrompt = PromptTemplates.buildInitialUserTrigger(
      module: session?.selectedModule.value ?? PracticeModule.mockInterview,
      role: session?.targetJobRole.value,
      topic: topic,
      targetCompany: session?.targetCompanyController.text.trim(),
      candidateName: resolvedName,
    );

    final agent = createConversationAgent(
      sessionController: session,
      candidateName: resolvedName,
      totalTargetTurns: totalTarget,
    );

    final systemPrompt = agent is EnglishPartnerAgent
        ? const EnglishPromptBuilder().buildSystemPrompt(agent.config, agent.memory)
        : const InterviewPromptBuilder().buildSystemPrompt(
            (agent as InterviewAgent).config,
            agent.memory,
          );

    yield* streamChatMessage(
      messages: [
        {'role': 'user', 'content': triggerPrompt},
      ],
      systemPrompt: systemPrompt,
      temperature: PromptTemplates.conversationTemperature,
      maxTokens: PromptTemplates.conversationMaxTokens,
      stop: PromptTemplates.conversationStopSequences,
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

    if (module == PracticeModule.mockInterview) {
      final config = InterviewConfig(
        jobRole: role,
        education: education,
        interviewType: interviewType ?? InterviewType.technical,
        targetCompany: targetCompany,
        technicalSkills: technicalSkills,
        softSkills: softSkills,
        difficulty: difficulty,
      );
      final agent = InterviewAgent(aiClient: _client, config: config)
        ..loadTranscript(transcriptHistory);

      final userMessages = transcriptHistory
          .where((m) => !m.isAi && m.text.trim().isNotEmpty)
          .toList();
      final totalUserWords = userMessages.fold<int>(
        0,
        (sum, m) => sum + m.text.trim().split(RegExp(r'\s+')).length,
      );
      if (userMessages.isEmpty || totalUserWords < 3) {
        return agent.generateFeedbackReport(
          sessionDuration: sessionDuration,
          transcriptOverride: transcriptHistory,
        );
      }

      final evalPrompts = const InterviewPromptBuilder().buildFeedbackReportPrompts(
        config: config,
        memory: agent.memory,
        transcriptHistory: transcriptHistory,
        metrics: speakingMetrics,
      );

      final rawReply = await sendChatMessage(
        messages: [
          {'role': 'user', 'content': evalPrompts.userPrompt},
        ],
        systemPrompt: evalPrompts.systemPrompt,
        temperature: PromptTemplates.evaluationTemperature,
        maxTokens: PromptTemplates.evaluationMaxTokens,
        stop: const [],
        sanitizeOutput: false,
        enforceSentenceLimit: false,
        disableReasoning: false,
        isReportCall: true,
      );

      final evaluation = EvaluationReportParser.parse(
        rawReply,
        module,
        speakingMetrics: speakingMetrics,
        expectedSelectedSkills: [...config.technicalSkills, ...config.softSkills],
        untestedTopics: agent.memory.remainingTopics,
        transcriptHistory: transcriptHistory,
      );
      if (evaluation == null) {
        throw const AiException(
          'Failed to parse valid evaluation results from AI provider response.',
        );
      }
      return evaluation;
    }

    final engConfig = EnglishConfig(topic: topic, difficulty: difficulty);
    final agent = EnglishPartnerAgent(aiClient: _client, config: engConfig)
      ..loadTranscript(transcriptHistory);

    final userMessages = transcriptHistory
        .where((m) => !m.isAi && m.text.trim().isNotEmpty)
        .toList();
    final totalUserWords = userMessages.fold<int>(
      0,
      (sum, m) => sum + m.text.trim().split(RegExp(r'\s+')).length,
    );
    if (userMessages.isEmpty || totalUserWords < 3) {
      return agent.generateFeedbackReport(
        sessionDuration: sessionDuration,
        transcriptOverride: transcriptHistory,
      );
    }

    final evalPrompts = const EnglishPromptBuilder().buildFeedbackReportPrompts(
      config: engConfig,
      transcriptHistory: transcriptHistory,
      metrics: speakingMetrics,
    );

    final rawReply = await sendChatMessage(
      messages: [
        {'role': 'user', 'content': evalPrompts.userPrompt},
      ],
      systemPrompt: evalPrompts.systemPrompt,
      temperature: PromptTemplates.evaluationTemperature,
      maxTokens: PromptTemplates.evaluationMaxTokens,
      stop: const [],
      sanitizeOutput: false,
      enforceSentenceLimit: false,
      disableReasoning: false,
      isReportCall: true,
    );

    final evaluation = EvaluationReportParser.parse(
      rawReply,
      module,
      speakingMetrics: speakingMetrics,
      transcriptHistory: transcriptHistory,
    );
    if (evaluation == null) {
      throw const AiException(
        'Failed to parse valid evaluation results from AI provider response.',
      );
    }
    return evaluation;
  }
}
