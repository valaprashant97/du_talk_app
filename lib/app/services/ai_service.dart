import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../core/utils/secure_storage_util.dart';
import '../data/enums/ai_provider.dart';
import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import '../modules/session/controllers/session_controller.dart';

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

/// Custom exception thrown when AI operations fail.
class AiException implements Exception {
  final String message;
  final int? statusCode;
  final AiProvider? provider;

  const AiException(this.message, {this.statusCode, this.provider});

  @override
  String toString() => message;
}

class AiService extends GetxService {
  static AiService get to => Get.find<AiService>();

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 45),
      sendTimeout: const Duration(seconds: 15),
    ),
  );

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
  final RxString openRouterModel = 'meta-llama/llama-3.3-70b-instruct'.obs;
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
    return this;
  }

  void initSync() {
    _initStorage();
    _loadSettings();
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
      if (oUrl != null && oUrl.isNotEmpty) ollamaBaseUrl.value = oUrl;

      final oModel = _read<String>(_keyOllamaModel);
      if (oModel != null && oModel.isNotEmpty) ollamaModel.value = oModel;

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
    } catch (e) {
      debugPrint('[AiService] Error saving AI settings: $e');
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
        // Test OpenRouter endpoint: /models with Authorization header
        if (targetKey.isEmpty) {
          throw const AiException(
            'OpenRouter API key is required. Please paste your API key.',
            statusCode: 401,
            provider: AiProvider.openRouter,
          );
        }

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
    final normalized = baseUrl.endsWith('/v1') ? baseUrl : '$baseUrl/v1';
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
        return data
            .map((item) => (item is Map && item['id'] != null) ? item['id'].toString() : '')
            .where((name) => name.isNotEmpty)
            .toList();
      }
    }
    return <String>[];
  }

  // --- Core Chat Generation ---

  Future<String> sendChatMessage({
    required List<Map<String, String>> messages,
    String? systemPrompt,
    double? temperature,
    int? maxTokens,
  }) async {
    if (!isConfigured) {
      throw AiException(
        activeProvider.value == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter API key is missing. Please enter your API key in Settings.',
        provider: activeProvider.value,
      );
    }

    if (_isTestEnv) {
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
  }) async {
    final baseUrl = ollamaBaseUrl.value;
    final model = ollamaModel.value;

    final body = {
      'model': model,
      'messages': messages,
      'stream': false,
      'options': {
        'temperature': temperature ?? 0.7,
        if (maxTokens != null) ...{'num_predict': maxTokens},
      },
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
            'temperature': temperature ?? 0.7,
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

  Future<String> _sendOpenRouterChat(
    List<Map<String, String>> messages, {
    double? temperature,
    int? maxTokens,
  }) async {
    final baseUrl = openRouterBaseUrl.value;
    final model = openRouterModel.value;
    final key = openRouterApiKey.value;

    final normalizedUrl = baseUrl.endsWith('/v1')
        ? '$baseUrl/chat/completions'
        : (baseUrl.contains('/v1/') ? '$baseUrl/chat/completions' : '$baseUrl/chat/completions');

    final body = {
      'model': model,
      'messages': messages,
      'temperature': temperature ?? 0.7,
      'max_tokens': maxTokens ?? 800,
    };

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
  }

  /// Removes deepseek/r1 reasoning tags (`<think>...</think>`) and trailing whitespace
  String _cleanResponseText(String text) {
    var cleaned = text.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '');
    return cleaned.trim();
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
          return 'Rate limit reached (429) for ${provider.displayName}. Please wait a moment or switch models.';
        }
        return 'Server returned error $status${serverMsg.isNotEmpty ? ': $serverMsg' : ''}.';
      case DioExceptionType.cancel:
        return 'Request was cancelled.';
      default:
        return 'Request error: ${e.message ?? 'Unknown network failure'}';
    }
  }

  // --- High-level Application Integration ---

  /// Generates the next AI response in a mock interview or English practice session
  Future<String> generateSessionReply({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    String? detectedLanguageCode,
  }) async {
    final session = sessionController ??
        (Get.isRegistered<SessionController>() ? Get.find<SessionController>() : null);

    final isEnglish = session?.selectedModule.value == PracticeModule.englishConversation;

    String systemPrompt;
    if (isEnglish) {
      final topic = session?.selectedTopic.value ?? 'Daily Conversation';
      final personality = session?.selectedPersonality.value.label ?? 'Friendly';
      final style = session?.selectedConversationStyle.value.label ?? 'Casual';
      final dialect = session?.selectedDialect.value.label ?? 'American English';

      systemPrompt = '''
You are a warm, supportive, and natural spoken English conversation coach in DuTalk.
- Conversation Topic: $topic
- Coach Personality: $personality
- Style: $style
- Accent/Dialect: $dialect
Guidelines:
1. Respond conversationally, keeping answers engaging and concise (2 to 4 sentences).
2. Briefly praise good communication, point out subtle phrasing improvements gently when appropriate, and ask a relevant follow-up question to keep the dialogue flowing.
3. Keep the tone natural, encouraging, and human-like.
''';
    } else {
      final role = session?.targetJobRole.value ?? 'Software Engineer';
      final diff = session?.mockDifficulty.value.label ?? 'Intermediate';
      final type = session?.selectedInterviewType.value.label ?? 'Technical';
      final skills = session?.selectedTechnicalSkills.join(', ') ?? 'Flutter, Dart, Clean Architecture';
      final company = session?.targetCompanyController.text.trim();
      final companyNote = (company != null && company.isNotEmpty) ? 'for $company' : '';

      systemPrompt = '''
You are an experienced, professional technical and domain interviewer at DuTalk conducting a $diff $type Interview $companyNote for the position of "$role".
Key Candidate Focus Areas: $skills.
Guidelines:
1. Act exclusively as the interviewer. Never break character.
2. Carefully evaluate the candidate's previous response in 1 concise sentence (acknowledge specific domain points or trade-offs mentioned).
3. Then immediately ask ONE focused, realistic follow-up technical question that digs deeper into architectural reasoning, edge-case management, or real-world problem-solving.
4. Keep the entire response under 70 words so that spoken audio playback remains crisp and natural.
''';
    }

    // Build recent conversation history
    final messages = <Map<String, String>>[];
    final recent = transcriptHistory.length > 8
        ? transcriptHistory.sublist(transcriptHistory.length - 8)
        : transcriptHistory;

    for (final item in recent) {
      messages.add({
        'role': item.isAi ? 'assistant' : 'user',
        'content': item.text,
      });
    }

    // Add current user input if not already at the end of transcript
    if (messages.isEmpty || messages.last['content'] != userInput) {
      messages.add({'role': 'user', 'content': userInput});
    }

    return await sendChatMessage(
      messages: messages,
      systemPrompt: systemPrompt,
      temperature: 0.7,
      maxTokens: 300,
    );
  }
}
