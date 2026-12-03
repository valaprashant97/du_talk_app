import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/data/enums/ai_provider.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/prompt_templates.dart';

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

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('PromptTemplates Budget, Placeholders & Option Coverage Tests', () {
    test('Mock Interview prompts cover all InterviewType x Difficulty combinations with zero brackets/braces and <=150 base tokens', () {
      for (final type in InterviewType.values) {
        for (final diff in DifficultyLevel.values) {
          final promptWithCompany = PromptTemplates.buildMockInterviewSystemPrompt(
            role: 'Flutter Developer',
            education: 'B.Tech (CSE)',
            interviewType: type,
            targetCompany: 'Infosys',
            technicalSkills: const ['Flutter', 'Dart', 'SQLite'],
            softSkills: const ['Communication', 'Problem Solving'],
            difficulty: diff,
            candidateName: 'Priya Patel',
            includeSmallModelExample: false,
            stageDirective: 'Stage 3/8 (Core Question): Ask 1 clear question.',
          );

          expect(promptWithCompany, isNot(contains('{')));
          expect(promptWithCompany, isNot(contains('}')));
          expect(promptWithCompany, isNot(contains('[')));
          expect(promptWithCompany, isNot(contains(']')));
          expect(promptWithCompany, contains('Infosys'));
          expect(promptWithCompany, contains('Priya Patel'));
          expect(promptWithCompany, contains('Flutter Developer'));
          expect(
            PromptTemplates.estimateTokenCount(promptWithCompany),
            lessThanOrEqualTo(150),
          );

          // Missing optional company, missing skills, default profile name 'Student User'
          final minimalPrompt = PromptTemplates.buildMockInterviewSystemPrompt(
            role: 'Software Engineer',
            education: '',
            interviewType: type,
            targetCompany: '',
            technicalSkills: const [],
            softSkills: const [],
            difficulty: diff,
            candidateName: 'Student User',
            includeSmallModelExample: false,
          );

          expect(minimalPrompt, isNot(contains('{')));
          expect(minimalPrompt, isNot(contains('}')));
          expect(minimalPrompt, isNot(contains('[')));
          expect(minimalPrompt, isNot(contains(']')));
          expect(minimalPrompt, contains('our company'));
          expect(minimalPrompt, isNot(contains('Student User')));
          expect(
            PromptTemplates.estimateTokenCount(minimalPrompt),
            lessThanOrEqualTo(150),
          );
        }
      }
    });

    test('English Conversation prompts cover all UI options cleanly under ~150 tokens with zero braces/brackets', () {
      for (final personality in AiPersonality.values) {
        for (final diff in DifficultyLevel.values) {
          for (final mode in CorrectionMode.values) {
            final prompt = PromptTemplates.buildEnglishConversationSystemPrompt(
              topic: 'Technology',
              difficulty: diff,
              personality: personality,
              dialect: LanguageDialect.hinglish,
              correctionMode: mode,
              conversationStyle: ConversationStyle.rolePlay,
              responseStyle: AiResponseStyle.shortSimple,
              candidateName: 'Student User',
              includeSmallModelExample: false,
            );

            expect(prompt, isNot(contains('{')));
            expect(prompt, isNot(contains('}')));
            expect(prompt, isNot(contains('[')));
            expect(prompt, isNot(contains(']')));
            expect(prompt, isNot(contains('Student User')));
            expect(
              PromptTemplates.estimateTokenCount(prompt),
              lessThanOrEqualTo(150),
            );
          }
        }
      }

      for (final dialect in LanguageDialect.values) {
        expect(PromptTemplates.mapDialectInstruction(dialect), isNotEmpty);
      }
      for (final style in ConversationStyle.values) {
        expect(PromptTemplates.mapConversationStyleInstruction(style), isNotEmpty);
      }
      for (final rStyle in AiResponseStyle.values) {
        expect(PromptTemplates.mapResponseStyleInstruction(rStyle), isNotEmpty);
      }
    });

    test('Small local model detection and <60 token few-shot example budget', () {
      expect(PromptTemplates.isSmallLocalModel('llama3.2'), isTrue);
      expect(PromptTemplates.isSmallLocalModel('llama3.2:latest'), isTrue);
      expect(PromptTemplates.isSmallLocalModel('gemma3:1b'), isTrue);
      expect(PromptTemplates.isSmallLocalModel('qwen2.5:1.5b'), isTrue);
      expect(PromptTemplates.isSmallLocalModel('phi3:3b'), isTrue);

      expect(PromptTemplates.isSmallLocalModel('qwen3.5:4b'), isFalse);
      expect(PromptTemplates.isSmallLocalModel('llama3.1:8b'), isFalse);
      expect(PromptTemplates.isSmallLocalModel('mistral:7b'), isFalse);
      expect(PromptTemplates.isSmallLocalModel('google/gemma-4-26b-a4b-it:free'), isFalse);

      final withoutEx = PromptTemplates.buildMockInterviewSystemPrompt(
        role: 'Backend Developer',
        difficulty: DifficultyLevel.intermediate,
        includeSmallModelExample: false,
      );
      final withEx = PromptTemplates.buildMockInterviewSystemPrompt(
        role: 'Backend Developer',
        difficulty: DifficultyLevel.intermediate,
        includeSmallModelExample: true,
      );
      final exampleAddedTokens =
          PromptTemplates.estimateTokenCount(withEx) -
          PromptTemplates.estimateTokenCount(withoutEx);
      expect(exampleAddedTokens, lessThanOrEqualTo(60));
    });

    test('Initial triggers inject real company/role/topic and omit placeholder tokens', () {
      final mockWithCompany = PromptTemplates.buildInitialUserTrigger(
        module: PracticeModule.mockInterview,
        role: 'Flutter Engineer',
        targetCompany: 'TCS',
        candidateName: 'Aarav',
      );
      expect(mockWithCompany, contains('Aarav'));
      expect(mockWithCompany, contains('Flutter Engineer'));
      expect(mockWithCompany, contains('TCS'));
      expect(mockWithCompany, isNot(contains('[')));
      expect(mockWithCompany, isNot(contains('{')));

      final engTrigger = PromptTemplates.buildInitialUserTrigger(
        module: PracticeModule.englishConversation,
        topic: 'Travel',
        candidateName: 'Student User',
      );
      expect(engTrigger, isNot(contains('Student User')));
      expect(engTrigger, contains('Travel'));
      expect(engTrigger, isNot(contains('[')));
    });

    test('InterviewFlowState progresses through greeting -> warmUp -> core -> followUp -> closing', () {
      final stages = List.generate(
        8,
        (turn) => PromptTemplates.computeInterviewFlowState(
          aiTurnCount: turn,
          totalTarget: 8,
          interviewType: InterviewType.technical,
          technicalSkills: const ['Flutter', 'SQLite'],
          softSkills: const ['Communication'],
        ).stage,
      );

      expect(stages[0], InterviewStage.greetingIntro);
      expect(stages[1], InterviewStage.warmUp);
      expect(stages, contains(InterviewStage.coreQuestion));
      expect(stages, contains(InterviewStage.followUp));
      expect(stages.last, InterviewStage.closing);
    });

    test('Rolling summary + recent window caps prompt history tightly', () {
      final longHistory = List.generate(
        10,
        (i) => TranscriptMessage(
          id: 'm_$i',
          isAi: i.isEven,
          senderName: i.isEven ? 'DuTalk AI' : 'You',
          text: i.isEven
              ? 'Interview question $i about architecture?'
              : 'Candidate answer $i explaining asynchronous streams and testing.',
          timestamp: '10:0$i AM',
        ),
      );

      final messages = PromptTemplates.buildConversationMessages(
        transcriptHistory: longHistory,
        currentUserInput: 'Here is my latest answer.',
      );

      // 1 local summary message + 6 recent turns + 1 current user turn = 8 max
      expect(messages.length, lessThanOrEqualTo(8));
      expect(messages.first['role'], equals('system'));
      expect(messages.first['content'], contains('Asked earlier:'));
      expect(messages.first['content'], contains('User shared:'));
      expect(messages.last['role'], equals('user'));
      expect(messages.last['content'], equals('Here is my latest answer.'));
    });

    test('Repeat request detector and local simplifier handle clarification turns locally', () {
      expect(PromptTemplates.isRepeatRequest('repeat'), isTrue);
      expect(PromptTemplates.isRepeatRequest('Could you say that again?'), isTrue);
      expect(PromptTemplates.isRepeatRequest('I did not understand'), isTrue);
      expect(PromptTemplates.isRepeatRequest('I used Bloc with streams.'), isFalse);

      final simplified = PromptTemplates.buildSimplifiedRepeatReply(
        'Good point. Could you please walk me through how you handle state?',
        userInput: 'I did not understand',
      );
      expect(simplified, contains('Please explain how you handle state?'));
      expect(simplified, contains('Let me ask simply.'));
    });
  });

  group('AiService HTTP Provider, Failover, Streaming & Evaluation Tests', () {
    test('Ollama request sends keep_alive, num_ctx, num_predict, and stop sequences and sanitizes output', () async {
      late Map<String, dynamic> capturedPayload;
      final adapter = _MockHttpAdapter((options, callIndex) async {
        expect(options.path, endsWith('/api/chat'));
        capturedPayload = jsonDecode(options.data as String) as Map<String, dynamic>;
        return _jsonResponse({
          'message': {
            'role': 'assistant',
            'content': '**(Warmly)** Nice answer! 😊 Why did you pick SQLite?',
          },
        });
      });

      final ai = AiService(customDio: Dio()..httpClientAdapter = adapter);
      ai.activeProvider.value = AiProvider.ollama;
      ai.ollamaBaseUrl.value = 'http://localhost:11434';
      ai.ollamaModel.value = 'llama3.2';

      final reply = await ai.generateSessionReply(
        userInput: 'I stored sessions in SQLite.',
        transcriptHistory: const [],
      );

      expect(capturedPayload['keep_alive'], equals(PromptTemplates.ollamaKeepAlive));
      expect(capturedPayload['options']['num_ctx'], equals(PromptTemplates.ollamaNumCtx));
      expect(capturedPayload['options']['num_predict'], equals(PromptTemplates.conversationMaxTokens));
      expect(capturedPayload['options']['stop'], equals(PromptTemplates.conversationStopSequences));
      expect(reply, equals('Nice answer! Why did you pick SQLite?'));
    });

    test('Silently retries once when raw response contains unresolved placeholders like [Company Name]', () async {
      final seenPrompts = <String>[];
      final adapter = _MockHttpAdapter((options, callIndex) async {
        final payload = jsonDecode(options.data as String) as Map<String, dynamic>;
        final msgs = (payload['messages'] as List).cast<Map<String, dynamic>>();
        seenPrompts.add(msgs.last['content'].toString());

        if (callIndex == 1) {
          return _jsonResponse({
            'message': {
              'role': 'assistant',
              'content': 'Welcome to [Company Name]! Tell me about your project.',
            },
          });
        }
        return _jsonResponse({
          'message': {
            'role': 'assistant',
            'content': 'Welcome! What project are you proudest of building?',
          },
        });
      });

      final ai = AiService(customDio: Dio()..httpClientAdapter = adapter);
      ai.activeProvider.value = AiProvider.ollama;
      ai.ollamaBaseUrl.value = 'http://localhost:11434';
      ai.ollamaModel.value = 'llama3.2';

      final reply = await ai.sendChatMessage(
        messages: const [
          {'role': 'user', 'content': 'Hi, I am ready.'},
        ],
      );

      expect(adapter.callCount, equals(2));
      expect(seenPrompts.last, equals(PromptTemplates.placeholderRetryInstruction));
      expect(reply, equals('Welcome! What project are you proudest of building?'));
    });

    test('OpenRouter :free model rotates through fallback list on HTTP 429', () async {
      final attemptedModels = <String>[];
      final adapter = _MockHttpAdapter((options, callIndex) async {
        final payload = jsonDecode(options.data as String) as Map<String, dynamic>;
        final model = payload['model'].toString();
        attemptedModels.add(model);

        if (callIndex <= 2) {
          return _jsonResponse({'error': 'Rate limited'}, statusCode: 429);
        }
        return _jsonResponse({
          'choices': [
            {
              'message': {'content': 'Good start! What tech stack do you use daily?'},
            },
          ],
        });
      });

      final ai = AiService(customDio: Dio()..httpClientAdapter = adapter);
      ai.activeProvider.value = AiProvider.openRouter;
      ai.openRouterApiKey.value = 'sk-or-v1-test-key';
      ai.openRouterModel.value = 'google/gemma-4-26b-a4b-it:free';

      final reply = await ai.sendChatMessage(
        messages: const [
          {'role': 'user', 'content': 'I build Flutter desktop tools.'},
        ],
      );

      expect(attemptedModels.length, equals(3));
      expect(attemptedModels[0], equals('google/gemma-4-26b-a4b-it:free'));
      expect(attemptedModels[1], equals('google/gemma-4-31b-it:free'));
      expect(attemptedModels[2], equals('meta-llama/llama-3.3-70b-instruct:free'));
      expect(reply, equals('Good start! What tech stack do you use daily?'));
    });

    test('Streams Ollama NDJSON token chunks cleanly', () async {
      final ndjson = [
        jsonEncode({'message': {'content': 'Great '}, 'done': false}),
        jsonEncode({'message': {'content': 'point! '}, 'done': false}),
        jsonEncode({'message': {'content': 'Why use streams?'}, 'done': true}),
      ].join('\n');

      final adapter = _MockHttpAdapter((options, callIndex) async {
        return ResponseBody(
          Stream.fromIterable([Uint8List.fromList(utf8.encode('$ndjson\n'))]),
          200,
          headers: {Headers.contentTypeHeader: ['application/x-ndjson']},
        );
      });

      final ai = AiService(customDio: Dio()..httpClientAdapter = adapter);
      ai.activeProvider.value = AiProvider.ollama;
      ai.ollamaBaseUrl.value = 'http://localhost:11434';
      ai.ollamaModel.value = 'llama3.2';

      final chunks = await ai.streamSessionReply(
        userInput: 'I prefer reactive streams for chat.',
        transcriptHistory: const [],
      ).toList();

      expect(chunks.join(), equals('Great point! Why use streams?'));
    });

    test('OpenRouter SSE terminates immediately on data: [DONE] without waiting for keep-alive EOF', () async {
      final rawCtrl = StreamController<Uint8List>();

      final adapter = _MockHttpAdapter((options, callIndex) async {
        scheduleMicrotask(() {
          if (!rawCtrl.isClosed) {
            rawCtrl.add(
              Uint8List.fromList(
                utf8.encode(
                  'data: {"choices":[{"delta":{"content":"Nice point! "}}]}\n'
                  'data: {"choices":[{"delta":{"content":"What next?"}}]}\n'
                  'data: [DONE]\n',
                ),
              ),
            );
          }
          // Intentionally keep rawCtrl open to simulate HTTP keep-alive socket idle
        });
        return ResponseBody(
          rawCtrl.stream,
          200,
          headers: {Headers.contentTypeHeader: ['text/event-stream']},
        );
      });

      final ai = AiService(customDio: Dio()..httpClientAdapter = adapter);
      ai.activeProvider.value = AiProvider.openRouter;
      ai.openRouterApiKey.value = 'sk-or-v1-test-key';
      ai.openRouterModel.value = 'google/gemma-4-26b-a4b-it:free';

      final chunks = await ai
          .streamSessionReply(
            userInput: 'I tested streaming SSE.',
            transcriptHistory: const [],
          )
          .toList()
          .timeout(const Duration(seconds: 2));

      expect(chunks.join(), equals('Nice point! What next?'));
    });

    test('Ollama NDJSON terminates immediately on done: true without waiting for EOF', () async {
      final rawCtrl = StreamController<Uint8List>();

      final adapter = _MockHttpAdapter((options, callIndex) async {
        scheduleMicrotask(() {
          if (!rawCtrl.isClosed) {
            rawCtrl.add(
              Uint8List.fromList(
                utf8.encode(
                  '${jsonEncode({'message': {'content': 'Hello there! '}, 'done': false})}\n'
                  '${jsonEncode({'message': {'content': 'How is your project?'}, 'done': true})}\n',
                ),
              ),
            );
          }
          // Intentionally leave rawCtrl open
        });
        return ResponseBody(
          rawCtrl.stream,
          200,
          headers: {Headers.contentTypeHeader: ['application/x-ndjson']},
        );
      });

      final ai = AiService(customDio: Dio()..httpClientAdapter = adapter);
      ai.activeProvider.value = AiProvider.ollama;
      ai.ollamaBaseUrl.value = 'http://localhost:11434';
      ai.ollamaModel.value = 'llama3.2';

      final chunks = await ai
          .streamSessionReply(
            userInput: 'Hello!',
            transcriptHistory: const [],
          )
          .toList()
          .timeout(const Duration(seconds: 2));

      expect(chunks.join(), equals('Hello there! How is your project?'));
    });

    test('Single JSON evaluation call injects code metrics and parses scores, strengths, sample rewrite, and next steps', () async {
      late String capturedEvalPrompt;
      final adapter = _MockHttpAdapter((options, callIndex) async {
        final payload = jsonDecode(options.data as String) as Map<String, dynamic>;
        final msgs = (payload['messages'] as List).cast<Map<String, dynamic>>();
        capturedEvalPrompt = msgs.last['content'].toString();

        return _jsonResponse({
          'message': {
            'role': 'assistant',
            'content': jsonEncode({
              'overall_score': 82,
              'overall_grade': 'Strong Performance',
              'summary': 'Clear and well-structured technical answers.',
              'communication': 84,
              'fluency': 80,
              'grammar': 85,
              'confidence': 79,
              'technical_relevance': 83,
              'strengths': [
                'Clear explanation of state management',
                'Relevant examples from Flutter projects',
                'Good pace and concise answers',
              ],
              'improvements': [
                'Add latency numbers when discussing SQLite',
                'Use STAR structure on teamwork questions',
                'Reduce filler words like basically',
              ],
              'improved_sample_answer': 'I reduced SQLite query time by 40 percent using indexed lookups.',
              'next_steps': [
                'Practice 2 behavioral STAR stories aloud.',
                'Rehearse database trade-offs in 2 sentences.',
              ],
            }),
          },
        });
      });

      final ai = AiService(customDio: Dio()..httpClientAdapter = adapter);
      ai.activeProvider.value = AiProvider.ollama;
      ai.ollamaBaseUrl.value = 'http://localhost:11434';
      ai.ollamaModel.value = 'llama3.2';

      final eval = await ai.generateSessionEvaluation(
        transcriptHistory: const [
          TranscriptMessage(
            id: 'ai_1',
            isAi: true,
            senderName: 'DuTalk AI',
            text: 'Tell me about a project.',
            timestamp: '10:00 AM',
          ),
          TranscriptMessage(
            id: 'u_1',
            isAi: false,
            senderName: 'You',
            text: 'Um I basically built a desktop Flutter app with SQLite.',
            timestamp: '10:01 AM',
          ),
        ],
        module: PracticeModule.mockInterview,
        role: 'Flutter Engineer',
        sessionDuration: const Duration(minutes: 2),
      );

      expect(adapter.callCount, equals(1));
      expect(capturedEvalPrompt, contains('fillers='));
      expect(capturedEvalPrompt, contains('wpm='));
      expect(eval.overallScore, equals(82));
      expect(eval.metrics.length, equals(10));
      expect(eval.keyStrengths.length, equals(3));
      expect(eval.areasToImprove.length, equals(3));
      expect(eval.improvedSampleAnswer, contains('40 percent'));
      expect(eval.nextSteps.length, equals(2));
      expect(
        eval.improvementTips.any((t) => t.contains('40 percent')),
        isTrue,
      );
    });
  });
}
