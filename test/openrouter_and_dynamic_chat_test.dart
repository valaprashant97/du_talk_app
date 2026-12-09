import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/data/enums/ai_provider.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/widgets/interview_transcript_panel.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/services/ai_service.dart';

typedef _MockFetchHandler = Future<ResponseBody> Function(
  RequestOptions options,
  int callIndex,
);

class _MockHttpAdapter implements HttpClientAdapter {
  final _MockFetchHandler handler;
  int callCount = 0;

  _MockHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    callCount++;
    return handler(options, callCount);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _sseResponse(List<String> chunks) {
  final sse = '${chunks.map((c) => 'data: ${jsonEncode({
        'choices': [
          {
            'delta': {'content': c},
          }
        ],
      })}\n\n').join()}data: [DONE]\n\n';
  return ResponseBody.fromString(
    sse,
    200,
    headers: {
      Headers.contentTypeHeader: ['text/event-stream'],
    },
  );
}

ResponseBody _errorResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('OpenRouter Error Parsing & Dynamic Initial Question', () {
    test('streamChatMessage extracts real JSON error message from ResponseBody on 401/402/400', () async {
      final dio = Dio();
      dio.httpClientAdapter = _MockHttpAdapter((options, callIndex) async {
        return _errorResponse(401, {
          'error': {'message': 'User not found.', 'code': 401},
        });
      });

      final ai = AiService(customDio: dio);
      ai.activeProvider.value = AiProvider.openRouter;
      ai.openRouterApiKey.value = 'sk-or-v1-invalid';
      ai.openRouterModel.value = 'google/gemma-4-26b-a4b-it:free';
      Get.put<AiService>(ai);

      await expectLater(
        () => ai
            .streamInitialQuestion()
            .toList(),
        throwsA(
          isA<AiException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.message, 'message', contains('User not found.')),
        ),
      );
    });

    test('streamInitialQuestion sends auth headers and streams dynamic OpenRouter opening question', () async {
      final dio = Dio();
      String? capturedAuth;
      String? capturedUrl;

      dio.httpClientAdapter = _MockHttpAdapter((options, callIndex) async {
        capturedAuth = options.headers['Authorization']?.toString();
        capturedUrl = options.uri.toString();
        return _sseResponse([
          'Hello! ',
          'Can you walk me through a Flutter project you built recently?',
        ]);
      });

      final ai = AiService(customDio: dio);
      ai.activeProvider.value = AiProvider.openRouter;
      ai.openRouterApiKey.value = 'sk-or-v1-testkey';
      ai.openRouterModel.value = 'openai/gpt-4o-mini';
      Get.put<AiService>(ai);

      final chunks = await ai.streamInitialQuestion().toList();
      expect(capturedUrl, 'https://openrouter.ai/api/v1/chat/completions');
      expect(capturedAuth, 'Bearer sk-or-v1-testkey');
      expect(
        chunks.join(),
        'Hello! Can you walk me through a Flutter project you built recently?',
      );
    });

    test('OpenRouter streaming sets max_tokens >= 1024, omits \\n\\n stop, and fails over on empty reasoning stream', () async {
      final dio = Dio();
      final requestedModels = <String>[];
      int? capturedMaxTokens;
      List<dynamic>? capturedStop;

      dio.httpClientAdapter = _MockHttpAdapter((options, callIndex) async {
        final decoded = jsonDecode(options.data.toString()) as Map<String, dynamic>;
        requestedModels.add(decoded['model'].toString());
        capturedMaxTokens ??= decoded['max_tokens'] as int?;
        capturedStop ??= decoded['stop'] as List<dynamic>?;

        if (callIndex == 1) {
          // First model emits only reasoning/empty content before [DONE]
          return ResponseBody.fromString(
            'data: ${jsonEncode({'choices': [{'delta': {'reasoning': 'thinking'}}]})}\n\ndata: [DONE]\n\n',
            200,
            headers: {Headers.contentTypeHeader: ['text/event-stream']},
          );
        }
        return _sseResponse(['Hi! ', 'Tell me about your Flutter experience.']);
      });

      final ai = AiService(customDio: dio);
      ai.activeProvider.value = AiProvider.openRouter;
      ai.openRouterApiKey.value = 'sk-or-v1-testkey';
      ai.openRouterModel.value = 'google/gemma-4-26b-a4b-it:free';
      Get.put<AiService>(ai);

      final chunks = await ai.streamInitialQuestion().toList();
      expect(requestedModels.length, 2);
      expect(capturedMaxTokens, greaterThanOrEqualTo(1024));
      expect(capturedStop ?? const [], isNot(contains('\n\n')));
      expect(chunks.join(), 'Hi! Tell me about your Flutter experience.');
    });

    test('OpenRouter streaming falls back to non-streaming completion when all streams emit empty/whitespace content', () async {
      final dio = Dio();
      int streamCalls = 0;
      int nonStreamCalls = 0;

      dio.httpClientAdapter = _MockHttpAdapter((options, callIndex) async {
        final decoded = jsonDecode(options.data.toString()) as Map<String, dynamic>;
        final isStream = decoded['stream'] == true;
        if (isStream) {
          streamCalls++;
          // Emit whitespace-only SSE chunk + [DONE]
          return _sseResponse(['   \n  ']);
        }
        nonStreamCalls++;
        return ResponseBody.fromString(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'role': 'assistant',
                  'content': 'Sure, tell me about your background in Flutter.',
                },
              }
            ],
          }),
          200,
          headers: {Headers.contentTypeHeader: ['application/json']},
        );
      });

      final ai = AiService(customDio: dio);
      ai.activeProvider.value = AiProvider.openRouter;
      ai.openRouterApiKey.value = 'sk-or-v1-testkey';
      ai.openRouterModel.value = 'openai/gpt-4o-mini';
      Get.put<AiService>(ai);

      final chunks = await ai.streamInitialQuestion().toList();
      expect(streamCalls, equals(3));
      expect(nonStreamCalls, equals(1));
      expect(
        chunks.join(),
        'Sure, tell me about your background in Flutter.',
      );
    });

    test('OpenRouter retries on temporary network timeout and 503 before succeeding', () async {
      final dio = Dio();
      int attempts = 0;

      dio.httpClientAdapter = _MockHttpAdapter((options, callIndex) async {
        attempts++;
        if (attempts == 1) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          );
        }
        if (attempts == 2) {
          return _errorResponse(503, {
            'error': {'message': 'Upstream temporarily unavailable'},
          });
        }
        return _sseResponse(['Recovered! ', 'What was your biggest technical challenge?']);
      });

      final ai = AiService(customDio: dio);
      ai.activeProvider.value = AiProvider.openRouter;
      ai.openRouterApiKey.value = 'sk-or-v1-testkey';
      ai.openRouterModel.value = 'openai/gpt-4o-mini';
      Get.put<AiService>(ai);

      final chunks = await ai.streamInitialQuestion().toList();
      expect(attempts, equals(3));
      expect(
        chunks.join(),
        'Recovered! What was your biggest technical challenge?',
      );
    });

    test('InterviewSessionController does not insert static greeting when OpenRouter fails, and retryQuestion recovers without duplicates', () async {
      final dio = Dio();
      var failNext = true;

      dio.httpClientAdapter = _MockHttpAdapter((options, callIndex) async {
        if (failNext) {
          return _errorResponse(402, {
            'error': {'message': 'Insufficient credits for this request.'},
          });
        }
        final decoded = jsonDecode(options.data.toString()) as Map<String, dynamic>;
        final msgs = decoded['messages'] as List;
        final lastUser = msgs.last['content'].toString();
        if (lastUser.contains('Can you hear me?')) {
          return _sseResponse(['Yes, I can hear you clearly. ', 'What role are you targeting?']);
        }
        return _sseResponse(['Welcome! ', 'Tell me about your recent software work.']);
      });

      final ai = AiService(customDio: dio);
      ai.activeProvider.value = AiProvider.openRouter;
      ai.openRouterApiKey.value = 'sk-or-v1-testkey';
      ai.openRouterModel.value = 'openai/gpt-4o-mini';
      Get.put<AiService>(ai);

      final sessionCtrl = SessionController();
      sessionCtrl.selectedModule.value = PracticeModule.mockInterview;
      Get.put<SessionController>(sessionCtrl);

      final ctrl = InterviewSessionController();
      Get.put<InterviewSessionController>(ctrl);

      // Wait for initial question attempt (which fails with 402)
      await Future.delayed(const Duration(milliseconds: 80));

      // No static welcome message inserted!
      expect(ctrl.transcriptMessages, isEmpty);
      expect(
        ctrl.questionErrorMessage.value,
        contains('Insufficient credits for this request.'),
      );

      // Retry initial question -> succeeds with 1 genuine AI message
      failNext = false;
      await ctrl.retryQuestion();
      expect(ctrl.questionErrorMessage.value, isEmpty);
      expect(ctrl.transcriptMessages.length, 1);
      expect(ctrl.transcriptMessages.first.isAi, isTrue);
      expect(
        ctrl.transcriptMessages.first.text,
        'Welcome! Tell me about your recent software work.',
      );

      // Now fail a user turn, then retry -> must NOT duplicate initial greeting
      failNext = true;
      await ctrl.submitUserMessage('Can you hear me?');
      expect(ctrl.transcriptMessages.length, 2); // 1 AI + 1 User
      expect(
        ctrl.questionErrorMessage.value,
        contains('Insufficient credits for this request.'),
      );

      failNext = false;
      await ctrl.retryQuestion();
      expect(ctrl.questionErrorMessage.value, isEmpty);
      expect(ctrl.transcriptMessages.length, 3); // 1 AI + 1 User + 1 AI reply
      expect(ctrl.transcriptMessages[0].isAi, isTrue);
      expect(ctrl.transcriptMessages[1].isAi, isFalse);
      expect(ctrl.transcriptMessages[1].text, 'Can you hear me?');
      expect(ctrl.transcriptMessages[2].isAi, isTrue);
      expect(
        ctrl.transcriptMessages[2].text,
        'Yes, I can hear you clearly. What role are you targeting?',
      );

      ctrl.onClose();
    });

    testWidgets('InterviewTranscriptPanel has no hardcoded default messages when messages is null', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: InterviewTranscriptPanel(messages: null),
          ),
        ),
      );
      expect(find.textContaining('Senior Flutter Developer'), findsNothing);
      expect(find.textContaining('Clean Architecture'), findsNothing);
    });
  });
}
