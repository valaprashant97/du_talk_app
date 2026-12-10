import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'dart:io' show Platform;
import '../data/enums/ai_provider.dart';

/// Exception thrown when an AI request fails or is misconfigured.
class AiClientException implements Exception {
  final String message;
  final int? statusCode;
  final AiProvider? provider;
  final bool isCancelled;

  const AiClientException(
    this.message, {
    this.statusCode,
    this.provider,
    this.isCancelled = false,
  });

  @override
  String toString() => message;
}

/// Handle allowing immediate cancellation of an in-flight streaming or
/// completion request (on End, Esc, new turn, or mode switch).
class AiCancellationHandle {
  CancelToken _token = CancelToken();
  bool _cancelled = false;

  bool get isCancelled => _cancelled || _token.isCancelled;
  CancelToken get token => _token;

  void cancel([String reason = 'Cancelled by user']) {
    _cancelled = true;
    if (!_token.isCancelled) {
      _token.cancel(reason);
    }
  }

  void reset() {
    _cancelled = false;
    _token = CancelToken();
  }
}

/// Request parameters for a single AI completion or stream.
class AiChatRequest {
  final String systemPrompt;
  final List<Map<String, String>> messages;
  final double temperature;
  final int maxTokens;
  final List<String> stop;
  final bool disableReasoning;
  final bool isReportCall;
  final String? modelOverride;
  final String? cacheRoutingKey;
  final Duration receiveTimeout;

  const AiChatRequest({
    required this.systemPrompt,
    required this.messages,
    this.temperature = 0.65,
    this.maxTokens = 160,
    this.stop = const [
      'Candidate:',
      'User:',
      'Learner:',
      'Interviewer:',
      'Partner:',
    ],
    this.disableReasoning = true,
    this.isReportCall = false,
    this.modelOverride,
    this.cacheRoutingKey,
    this.receiveTimeout = const Duration(seconds: 22),
  });
}

/// Provider endpoint configuration snapshot read from settings.
class AiEndpointConfig {
  final AiProvider provider;
  final String baseUrl;
  final String model;
  final String reportModel;
  final String apiKey;

  const AiEndpointConfig({
    required this.provider,
    required this.baseUrl,
    required this.model,
    String? reportModel,
    this.apiKey = '',
  }) : reportModel = (reportModel != null && reportModel != '') ? reportModel : model;

  bool get isConfigured {
    if (provider == AiProvider.ollama) {
      return baseUrl.trim().isNotEmpty && model.trim().isNotEmpty;
    }
    return baseUrl.trim().isNotEmpty &&
        model.trim().isNotEmpty &&
        apiKey.trim().isNotEmpty;
  }
}

/// Shared transport client supporting streaming SSE/NDJSON, request cancellation,
/// timeouts, single transient retry, reasoning suppression, and prompt-cache-friendly
/// routing over one reused [Dio] instance.
class AiClient {
  static const int ollamaNumCtx = 2048;
  static const String ollamaKeepAlive = '15m';

  /// Live, fast OpenRouter free models ordered by reliability and low TTFT.
  static const List<String> openRouterFreeFallbacks = [
    'nvidia/nemotron-3.5-lightning:free',
    'google/gemma-4-26b-a4b-it:free',
    'google/gemma-4-31b-it:free',
    'openrouter/free',
  ];

  final Dio dio;
  final AiEndpointConfig Function() configProvider;

  // Sticky healthy fallback model cache for OpenRouter :free pools
  final Map<String, String> _stickyFreeModel = {};
  final Set<String> _mandatoryReasoningModels = {};

  AiClient({
    required this.dio,
    required this.configProvider,
  });

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  void clearSessionRoutingCache() {
    _stickyFreeModel.clear();
  }

  static String normalizeUrl(String url) {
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

  static List<Map<String, String>> prependSystemPrompt(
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

  static List<String> buildOpenRouterCandidateModels(
    String primaryModel, {
    String? stickyHealthyModel,
  }) {
    final trimmed = primaryModel.trim();
    final candidates = <String>[];
    if (stickyHealthyModel != null &&
        stickyHealthyModel.isNotEmpty &&
        trimmed.contains(':free')) {
      candidates.add(stickyHealthyModel);
    }
    if (trimmed.isNotEmpty && !candidates.contains(trimmed)) {
      candidates.add(trimmed);
    }
    if (trimmed.isEmpty || trimmed.contains(':free')) {
      for (final fallback in openRouterFreeFallbacks) {
        if (!candidates.contains(fallback)) {
          candidates.add(fallback);
        }
      }
    }
    return candidates;
  }

  /// Streams raw text deltas from the active provider with cancellation,
  /// timeouts, and a single transient retry (before emitting tokens).
  Stream<String> streamChat(
    AiChatRequest request, {
    AiCancellationHandle? cancelHandle,
  }) async* {
    final endpoint = configProvider();
    _validateEndpoint(endpoint);
    if (request.messages.isEmpty) {
      throw const AiClientException(
        'No conversation messages provided for AI generation.',
      );
    }

    final formatted = prependSystemPrompt(request.messages, request.systemPrompt);
    final token = cancelHandle?.token;

    try {
      final sourceStream = endpoint.provider == AiProvider.ollama
          ? _streamOllama(endpoint, request, formatted, cancelToken: token)
          : _streamOpenRouter(
              endpoint,
              request,
              formatted,
              cancelToken: token,
            );
      await for (final chunk in sourceStream) {
        yield chunk;
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || (cancelHandle?.isCancelled ?? false)) {
        throw AiClientException(
          'Request was cancelled.',
          provider: endpoint.provider,
          isCancelled: true,
        );
      }
      final msg = await formatDioErrorAsync(e, endpoint.provider, endpoint.baseUrl);
      throw AiClientException(
        msg,
        statusCode: e.response?.statusCode,
        provider: endpoint.provider,
      );
    }
  }

  /// Executes a single non-streaming completion (used for end-of-session reports
  /// or retries).
  Future<String> completeChat(
    AiChatRequest request, {
    AiCancellationHandle? cancelHandle,
  }) async {
    final endpoint = configProvider();
    _validateEndpoint(endpoint);
    if (request.messages.isEmpty) {
      throw const AiClientException(
        'No conversation messages provided for AI generation.',
      );
    }

    final formatted = prependSystemPrompt(request.messages, request.systemPrompt);
    final token = cancelHandle?.token;

    try {
      if (endpoint.provider == AiProvider.ollama) {
        return await _completeOllama(
          endpoint,
          request,
          formatted,
          cancelToken: token,
        );
      }
      return await _completeOpenRouter(
        endpoint,
        request,
        formatted,
        cancelToken: token,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || (cancelHandle?.isCancelled ?? false)) {
        throw AiClientException(
          'Request was cancelled.',
          provider: endpoint.provider,
          isCancelled: true,
        );
      }
      final msg = await formatDioErrorAsync(e, endpoint.provider, endpoint.baseUrl);
      throw AiClientException(
        msg,
        statusCode: e.response?.statusCode,
        provider: endpoint.provider,
      );
    }
  }

  /// Runs a lightweight non-blocking background summarization call.
  /// Returns `null` silently on cancellation, error, or timeout.
  Future<String?> completeInBackground(
    AiChatRequest request, {
    AiCancellationHandle? cancelHandle,
  }) async {
    try {
      final result = await completeChat(
        request,
        cancelHandle: cancelHandle,
      ).timeout(const Duration(seconds: 12));
      final trimmed = result.trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  /// Pre-warms a local Ollama model and caches its static [systemPrompt] KV prefix
  /// without generating tokens (`num_predict: 0`), preventing cold-load pauses.
  Future<void> warmUp({
    String? systemPrompt,
    String? modelOverride,
    AiCancellationHandle? cancelHandle,
  }) async {
    final endpoint = configProvider();
    if (!endpoint.isConfigured || endpoint.provider != AiProvider.ollama) return;
    final baseUrl = normalizeUrl(endpoint.baseUrl);
    final model = (modelOverride != null && modelOverride.trim().isNotEmpty)
        ? modelOverride.trim()
        : endpoint.model.trim();
    if (model.isEmpty) return;

    final messages = <Map<String, String>>[];
    if (systemPrompt != null && systemPrompt.trim().isNotEmpty) {
      messages.add({'role': 'system', 'content': systemPrompt.trim()});
    }

    try {
      await dio.post(
        '$baseUrl/api/chat',
        data: jsonEncode({
          'model': model,
          'messages': messages,
          'stream': false,
          'keep_alive': ollamaKeepAlive,
          'think': false,
          'options': {'num_predict': 0, 'num_ctx': ollamaNumCtx},
        }),
        cancelToken: cancelHandle?.token,
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            if (endpoint.apiKey.isNotEmpty) 'Authorization': 'Bearer ${endpoint.apiKey}',
          },
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
    } catch (_) {
      // Best-effort warmup only.
    }
  }

  void _validateEndpoint(AiEndpointConfig endpoint) {
    if (!endpoint.isConfigured) {
      throw AiClientException(
        endpoint.provider == AiProvider.ollama
            ? 'Ollama is not configured. Please set the Base URL and Model in Settings.'
            : 'OpenRouter API key is missing. Please enter your API key in Settings.',
        provider: endpoint.provider,
      );
    }
  }

  String _resolveEffectiveModel(AiEndpointConfig endpoint, AiChatRequest req) {
    if (req.modelOverride != null && req.modelOverride!.trim().isNotEmpty) {
      return req.modelOverride!.trim();
    }
    return req.isReportCall
        ? endpoint.reportModel.trim()
        : endpoint.model.trim();
  }

  // --- Ollama Transport ---

  Stream<String> _streamOllama(
    AiEndpointConfig endpoint,
    AiChatRequest request,
    List<Map<String, String>> messages, {
    CancelToken? cancelToken,
  }) async* {
    final baseUrl = normalizeUrl(endpoint.baseUrl);
    final model = _resolveEffectiveModel(endpoint, request);
    final headers = <String, dynamic>{
      'Content-Type': 'application/json',
      if (endpoint.apiKey.isNotEmpty) 'Authorization': 'Bearer ${endpoint.apiKey}',
    };

    final body = <String, dynamic>{
      'model': model,
      'messages': messages,
      'stream': true,
      'keep_alive': ollamaKeepAlive,
      if (request.disableReasoning) 'think': false,
      'options': {
        'temperature': request.temperature,
        'num_predict': request.isReportCall
            ? math.max(request.maxTokens, 1600)
            : request.maxTokens,
        'num_ctx': request.isReportCall
            ? math.max(ollamaNumCtx, 4096)
            : ollamaNumCtx,
        if (request.stop.isNotEmpty) 'stop': request.stop,
      },
    };

    for (var attempt = 0; attempt < 2; attempt++) {
      var emittedAny = false;
      try {
        final response = await dio.post<ResponseBody>(
          '$baseUrl/api/chat',
          data: jsonEncode(body),
          cancelToken: cancelToken,
          options: Options(
            headers: headers,
            responseType: ResponseType.stream,
            sendTimeout: const Duration(seconds: 10),
            receiveTimeout: request.receiveTimeout,
          ),
        );

        final stream = response.data?.stream;
        if (stream == null) {
          throw const AiClientException(
            'Failed to open stream from Ollama.',
            provider: AiProvider.ollama,
          );
        }

        await for (final delta in parseNdjsonOrSseStream(
          stream,
          provider: AiProvider.ollama,
        )) {
          if (cancelToken?.isCancelled ?? false) return;
          if (delta.isNotEmpty) {
            emittedAny = true;
            yield delta;
          }
        }
        return;
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) rethrow;
        if (e.response?.statusCode == 404) {
          final altResponse = await dio.post<ResponseBody>(
            '$baseUrl/v1/chat/completions',
            data: jsonEncode({
              'model': model,
              'messages': messages,
              'stream': true,
              'temperature': request.temperature,
              'max_tokens': request.maxTokens,
              if (request.disableReasoning) 'reasoning_effort': 'none',
              if (request.stop.isNotEmpty) 'stop': request.stop,
            }),
            cancelToken: cancelToken,
            options: Options(
              headers: headers,
              responseType: ResponseType.stream,
              sendTimeout: const Duration(seconds: 10),
              receiveTimeout: request.receiveTimeout,
            ),
          );
          final altStream = altResponse.data?.stream;
          if (altStream != null) {
            await for (final delta in parseNdjsonOrSseStream(
              altStream,
              provider: AiProvider.ollama,
            )) {
              if (cancelToken?.isCancelled ?? false) return;
              if (delta.isNotEmpty) yield delta;
            }
            return;
          }
        }
        if (!emittedAny && attempt == 0 && _isTransientError(e)) {
          await Future.delayed(Duration(milliseconds: _isTestEnv ? 10 : 200));
          continue;
        }
        rethrow;
      }
    }
  }

  Future<String> _completeOllama(
    AiEndpointConfig endpoint,
    AiChatRequest request,
    List<Map<String, String>> messages, {
    CancelToken? cancelToken,
  }) async {
    final baseUrl = normalizeUrl(endpoint.baseUrl);
    final model = _resolveEffectiveModel(endpoint, request);
    final headers = <String, dynamic>{
      'Content-Type': 'application/json',
      if (endpoint.apiKey.isNotEmpty) 'Authorization': 'Bearer ${endpoint.apiKey}',
    };

    final body = <String, dynamic>{
      'model': model,
      'messages': messages,
      'stream': false,
      'keep_alive': ollamaKeepAlive,
      if (request.isReportCall) 'format': 'json',
      if (request.disableReasoning) 'think': false,
      'options': {
        'temperature': request.temperature,
        'num_predict': request.isReportCall
            ? math.max(request.maxTokens, 1600)
            : request.maxTokens,
        'num_ctx': request.isReportCall
            ? math.max(ollamaNumCtx, 4096)
            : ollamaNumCtx,
        if (request.stop.isNotEmpty) 'stop': request.stop,
      },
    };

    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await dio.post(
          '$baseUrl/api/chat',
          data: jsonEncode(body),
          cancelToken: cancelToken,
          options: Options(
            headers: headers,
            sendTimeout: const Duration(seconds: 10),
            receiveTimeout: request.receiveTimeout,
          ),
        );
        if (response.statusCode == 200 && response.data is Map) {
          final msg = response.data['message'];
          if (msg is Map && msg['content'] != null) {
            return stripThinkBlocks(msg['content'].toString());
          }
        }
        throw const AiClientException(
          'Invalid response structure received from Ollama.',
          provider: AiProvider.ollama,
        );
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) rethrow;
        if (e.response?.statusCode == 404) {
          final alt = await dio.post(
            '$baseUrl/v1/chat/completions',
            data: jsonEncode({
              'model': model,
              'messages': messages,
              'temperature': request.temperature,
              'max_tokens': request.maxTokens,
              if (request.disableReasoning) 'reasoning_effort': 'none',
              if (request.stop.isNotEmpty) 'stop': request.stop,
            }),
            cancelToken: cancelToken,
            options: Options(
              headers: headers,
              sendTimeout: const Duration(seconds: 10),
              receiveTimeout: request.receiveTimeout,
            ),
          );
          if (alt.statusCode == 200 && alt.data is Map) {
            final choices = alt.data['choices'];
            if (choices is List && choices.isNotEmpty) {
              final content = choices[0]['message']?['content'];
              if (content != null) return stripThinkBlocks(content.toString());
            }
          }
        }
        if (attempt == 0 && _isTransientError(e)) {
          await Future.delayed(Duration(milliseconds: _isTestEnv ? 10 : 250));
          continue;
        }
        rethrow;
      }
    }
    throw const AiClientException(
      'Ollama request failed after retry.',
      provider: AiProvider.ollama,
    );
  }

  // --- OpenRouter Transport ---

  Stream<String> _streamOpenRouter(
    AiEndpointConfig endpoint,
    AiChatRequest request,
    List<Map<String, String>> messages, {
    CancelToken? cancelToken,
  }) async* {
    final clean = normalizeUrl(endpoint.baseUrl);
    final normalizedBase = clean.endsWith('/v1') ? clean : '$clean/v1';
    final url = '$normalizedBase/chat/completions';
    final primaryModel = _resolveEffectiveModel(endpoint, request);

    final candidates = buildOpenRouterCandidateModels(
      primaryModel,
      stickyHealthyModel: _stickyFreeModel[primaryModel],
    );
    final attemptModels = candidates.length > 1
        ? [...candidates, candidates.last]
        : [candidates.first, candidates.first, candidates.first];

    DioException? lastError;
    final orStop = request.stop.where((s) => s != '\n\n').toList();

    for (var attempt = 0; attempt < attemptModels.length; attempt++) {
      if (cancelToken?.isCancelled ?? false) return;
      final activeModel = attemptModels[attempt];

      final includeReasoningControl =
          !_mandatoryReasoningModels.contains(activeModel);
      final effectiveMaxTokens = math.max(request.maxTokens, 1024);

      final body = <String, dynamic>{
        'model': activeModel,
        'messages': messages,
        'stream': true,
        'temperature': request.temperature,
        'max_tokens': effectiveMaxTokens,
        if (orStop.isNotEmpty) 'stop': orStop,
        if (request.cacheRoutingKey != null && request.cacheRoutingKey!.isNotEmpty)
          'user': request.cacheRoutingKey,
        if (includeReasoningControl)
          'reasoning': request.disableReasoning
              ? const {'effort': 'none', 'exclude': true}
              : const {'effort': 'low', 'exclude': true},
      };

      var emittedAny = false;
      try {
        final response = await dio.post<ResponseBody>(
          url,
          data: jsonEncode(body),
          cancelToken: cancelToken,
          options: Options(
            headers: {
              'Authorization': 'Bearer ${endpoint.apiKey}',
              'HTTP-Referer': 'https://dutalk.app',
              'X-Title': 'DuTalk',
              'Content-Type': 'application/json',
            },
            responseType: ResponseType.stream,
            sendTimeout: const Duration(seconds: 10),
            receiveTimeout: request.receiveTimeout,
          ),
        );

        final stream = response.data?.stream;
        if (stream == null) {
          throw const AiClientException(
            'Failed to open stream from OpenRouter.',
            provider: AiProvider.openRouter,
          );
        }

        var hasNonWhitespace = false;
        final leadingBuffer = StringBuffer();
        await for (final delta in parseNdjsonOrSseStream(
          stream,
          provider: AiProvider.openRouter,
        )) {
          if (cancelToken?.isCancelled ?? false) return;
          if (delta.isEmpty) continue;
          if (!hasNonWhitespace) {
            leadingBuffer.write(delta);
            if (delta.trim().isNotEmpty) {
              hasNonWhitespace = true;
              emittedAny = true;
              if (primaryModel.contains(':free')) {
                _stickyFreeModel[primaryModel] = activeModel;
              }
              yield leadingBuffer.toString();
              leadingBuffer.clear();
            }
          } else {
            emittedAny = true;
            yield delta;
          }
        }
        if (hasNonWhitespace) return;

        if (attempt < attemptModels.length - 1) {
          await Future.delayed(
            Duration(milliseconds: _openRouterBackoffMs(attempt)),
          );
          continue;
        }

        // Single non-streaming fallback if stream yielded empty content
        final fallback = await _completeOpenRouter(
          endpoint,
          request,
          messages,
          cancelToken: cancelToken,
        );
        if (fallback.trim().isNotEmpty) {
          yield fallback;
          return;
        }

        throw AiClientException(
          'OpenRouter returned an empty response for "$activeModel". Please retry or select another model in Settings.',
          provider: AiProvider.openRouter,
        );
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) rethrow;
        lastError = e;

        // If endpoint rejects reasoning: {effort: none} (HTTP 400), remember and retry once immediately
        if (!emittedAny && e.response?.statusCode == 400 && includeReasoningControl) {
          final errText = await extractServerErrorMessageAsync(e.response?.data);
          if (errText.toLowerCase().contains('reasoning')) {
            _mandatoryReasoningModels.add(activeModel);
            attemptModels.insert(attempt + 1, activeModel);
            continue;
          }
          if (errText.isNotEmpty) {
            throw AiClientException(
              'Bad request (400) for OpenRouter: $errText',
              statusCode: 400,
              provider: AiProvider.openRouter,
            );
          }
        }

        // Fail fast on account daily free-tier exhaustion instead of wasting retries across aliases
        if (!emittedAny && e.response?.statusCode == 429) {
          final errText = await extractServerErrorMessageAsync(e.response?.data);
          if (errText.toLowerCase().contains('free-models-per-day')) {
            throw AiClientException(
              'OpenRouter daily free-tier limit reached: $errText Switch to Ollama in Settings or wait until daily reset.',
              statusCode: 429,
              provider: AiProvider.openRouter,
            );
          }
        }

        final retryable = _isRetryableOpenRouterError(
          e,
          hasFallbackModels: candidates.length > 1,
        );
        if (!emittedAny && retryable && attempt < attemptModels.length - 1) {
          final delayMs = _openRouterBackoffMs(
            attempt,
            retryAfterHeader: candidates.length == 1
                ? e.response?.headers.value('retry-after')
                : null,
          );
          await Future.delayed(Duration(milliseconds: delayMs));
          continue;
        }
        rethrow;
      }
    }

    if (lastError != null) throw lastError;
    throw const AiClientException(
      'OpenRouter stream failed after retry.',
      provider: AiProvider.openRouter,
    );
  }

  Future<String> _completeOpenRouter(
    AiEndpointConfig endpoint,
    AiChatRequest request,
    List<Map<String, String>> messages, {
    CancelToken? cancelToken,
  }) async {
    final clean = normalizeUrl(endpoint.baseUrl);
    final normalizedBase = clean.endsWith('/v1') ? clean : '$clean/v1';
    final url = '$normalizedBase/chat/completions';
    final primaryModel = _resolveEffectiveModel(endpoint, request);

    final candidates = buildOpenRouterCandidateModels(
      primaryModel,
      stickyHealthyModel: _stickyFreeModel[primaryModel],
    );
    final attemptModels = candidates.length > 1
        ? [...candidates, candidates.last]
        : [candidates.first, candidates.first, candidates.first];

    DioException? lastError;
    final orStop = request.stop.where((s) => s != '\n\n').toList();

    for (var attempt = 0; attempt < attemptModels.length; attempt++) {
      final activeModel = attemptModels[attempt];
      final includeReasoningControl =
          !_mandatoryReasoningModels.contains(activeModel);
      final effectiveMaxTokens = request.isReportCall
          ? math.max(request.maxTokens, 1600)
          : math.max(request.maxTokens, 1024);

      final body = <String, dynamic>{
        'model': activeModel,
        'messages': messages,
        'temperature': request.temperature,
        'max_tokens': effectiveMaxTokens,
        if (orStop.isNotEmpty) 'stop': orStop,
        if (request.cacheRoutingKey != null && request.cacheRoutingKey!.isNotEmpty)
          'user': request.cacheRoutingKey,
        if (includeReasoningControl)
          'reasoning': (request.disableReasoning || activeModel == 'openrouter/free')
              ? const {'effort': 'none', 'exclude': true}
              : const {'effort': 'low', 'exclude': true},
      };

      try {
        final response = await dio.post(
          url,
          data: jsonEncode(body),
          cancelToken: cancelToken,
          options: Options(
            headers: {
              'Authorization': 'Bearer ${endpoint.apiKey}',
              'HTTP-Referer': 'https://dutalk.app',
              'X-Title': 'DuTalk',
              'Content-Type': 'application/json',
            },
            sendTimeout: const Duration(seconds: 10),
            receiveTimeout: request.receiveTimeout,
          ),
        );

        if (response.statusCode == 200 && response.data is Map) {
          final choices = response.data['choices'];
          if (choices is List && choices.isNotEmpty && choices[0] is Map) {
            final choice = choices[0] as Map;
            final msg = choice['message'];
            final raw = msg is Map
                ? extractOpenRouterContent(msg['content'])
                : (choice['text']?.toString() ?? '');
            final cleaned = stripThinkBlocks(raw);
            if (cleaned.isNotEmpty) {
              if (primaryModel.contains(':free')) {
                _stickyFreeModel[primaryModel] = activeModel;
              }
              return cleaned;
            }
          }
        }

        if (attempt < attemptModels.length - 1) {
          await Future.delayed(
            Duration(milliseconds: _openRouterBackoffMs(attempt)),
          );
          continue;
        }
        throw AiClientException(
          'OpenRouter returned an empty response for "$activeModel".',
          provider: AiProvider.openRouter,
        );
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) rethrow;
        lastError = e;

        if (e.response?.statusCode == 400 && includeReasoningControl) {
          final errText = extractServerErrorMessageSync(e.response?.data);
          if (errText.toLowerCase().contains('reasoning')) {
            _mandatoryReasoningModels.add(activeModel);
            attemptModels.insert(attempt + 1, activeModel);
            continue;
          }
        }

        if (e.response?.statusCode == 429) {
          final errText = extractServerErrorMessageSync(e.response?.data);
          if (errText.toLowerCase().contains('free-models-per-day')) {
            throw AiClientException(
              'OpenRouter daily free-tier limit reached: $errText Switch to Ollama in Settings or wait until daily reset.',
              statusCode: 429,
              provider: AiProvider.openRouter,
            );
          }
        }

        final retryable = _isRetryableOpenRouterError(
          e,
          hasFallbackModels: candidates.length > 1,
        );
        if (retryable && attempt < attemptModels.length - 1) {
          await Future.delayed(
            Duration(milliseconds: _openRouterBackoffMs(attempt)),
          );
          continue;
        }
        rethrow;
      }
    }

    if (lastError != null) throw lastError;
    throw const AiClientException(
      'OpenRouter request failed after retry.',
      provider: AiProvider.openRouter,
    );
  }

  // --- Shared Stream & Response Parsing ---

  static Stream<String> parseNdjsonOrSseStream(
    Stream<List<int>> byteStream, {
    AiProvider? provider,
  }) async* {
    await for (final rawLine in byteStream
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      var payload = line;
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
            throw AiClientException(
              errMsg.isNotEmpty ? errMsg : 'AI stream error received.',
              provider: provider,
            );
          }
          final isOllamaDone = decoded['done'] == true;
          final msg = decoded['message'];
          if (msg is Map && msg['content'] != null) {
            final content = msg['content'].toString();
            if (content.isNotEmpty) yield content;
            if (isOllamaDone) return;
            continue;
          }
          if (decoded['response'] != null) {
            final resp = decoded['response'].toString();
            if (resp.isNotEmpty) yield resp;
            if (isOllamaDone) return;
            continue;
          }
          if (isOllamaDone) {
            return;
          }

          final choices = decoded['choices'];
          if (choices is List && choices.isNotEmpty && choices[0] is Map) {
            final choice = choices[0] as Map;
            if (choice['error'] != null) {
              final err = choice['error'];
              final errMsg = err is Map
                  ? (err['message']?.toString() ?? err.toString())
                  : err.toString();
              throw AiClientException(
                errMsg.isNotEmpty ? errMsg : 'AI stream error received.',
                provider: provider,
              );
            }
            final delta = choice['delta'];
            if (delta is Map && delta['content'] != null) {
              final content = extractOpenRouterContent(delta['content']);
              if (content.isNotEmpty) yield content;
              continue;
            }
            final fullMsg = choice['message'];
            if (fullMsg is Map && fullMsg['content'] != null) {
              final content = extractOpenRouterContent(fullMsg['content']);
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
      } on AiClientException {
        rethrow;
      } catch (_) {
        // Ignore SSE keep-alive comments or partial frames
      }
    }
  }

  static String extractOpenRouterContent(dynamic rawContent) {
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

  static String stripThinkBlocks(String text) {
    return text.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').trim();
  }

  bool _isTransientError(DioException e) {
    return e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError;
  }

  bool _isRetryableOpenRouterError(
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
      if (seconds != null && seconds > 0 && seconds <= 4) {
        return seconds * 1000;
      }
    }
    final shift = math.min(attempt, 3);
    return math.min(2400, 150 * (1 << shift));
  }

  // --- Error Formatting (Never logs API keys) ---

  static String extractServerErrorMessageSync(dynamic data) {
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

  static Future<String> extractServerErrorMessageAsync(dynamic data) async {
    if (data is ResponseBody) {
      try {
        final bytes = <int>[];
        await for (final chunk in data.stream) {
          bytes.addAll(chunk);
          if (bytes.length >= 8192) break;
        }
        final text = const Utf8Decoder(allowMalformed: true).convert(bytes);
        return extractServerErrorMessageSync(text);
      } catch (_) {
        return '';
      }
    }
    return extractServerErrorMessageSync(data);
  }

  static Future<String> formatDioErrorAsync(
    DioException e,
    AiProvider provider,
    String baseUrl,
  ) async {
    final serverMsg = e.type == DioExceptionType.badResponse
        ? await extractServerErrorMessageAsync(e.response?.data)
        : '';
    return formatDioError(
      e,
      provider,
      baseUrl,
      serverMsgOverride: serverMsg,
    );
  }

  static String formatDioError(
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
        final serverMsg =
            (serverMsgOverride != null && serverMsgOverride.isNotEmpty)
                ? serverMsgOverride
                : extractServerErrorMessageSync(e.response?.data);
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
        debugPrint('[AiClient] Request error: ${e.message}');
        return 'Request error: ${e.message ?? 'Unknown network failure'}';
    }
  }
}
