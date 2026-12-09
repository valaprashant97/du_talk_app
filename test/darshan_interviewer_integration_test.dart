import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/data/database/app_database_service.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/profile_model.dart';
import 'package:du_talk_app/app/data/models/session_tracking_models.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/ollama_prompt_builder.dart';
import 'package:du_talk_app/app/services/tts_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockOllamaAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _MockOllamaAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() async {
    Get.reset();
    await AppDatabase.instance.close();
  });

  tearDown(() async {
    Get.reset();
    await AppDatabase.instance.close();
  });

  group('OllamaPromptBuilder', () {
    test('computes deterministic time-of-day greetings', () {
      expect(
        OllamaPromptBuilder.computeTimeOfDayGreeting(DateTime(2026, 1, 1, 5, 0)),
        equals('Good morning'),
      );
      expect(
        OllamaPromptBuilder.computeTimeOfDayGreeting(DateTime(2026, 1, 1, 11, 59)),
        equals('Good morning'),
      );
      expect(
        OllamaPromptBuilder.computeTimeOfDayGreeting(DateTime(2026, 1, 1, 12, 0)),
        equals('Good afternoon'),
      );
      expect(
        OllamaPromptBuilder.computeTimeOfDayGreeting(DateTime(2026, 1, 1, 16, 59)),
        equals('Good afternoon'),
      );
      expect(
        OllamaPromptBuilder.computeTimeOfDayGreeting(DateTime(2026, 1, 1, 17, 0)),
        equals('Good evening'),
      );
      expect(
        OllamaPromptBuilder.computeTimeOfDayGreeting(DateTime(2026, 1, 1, 21, 59)),
        equals('Good evening'),
      );
      expect(
        OllamaPromptBuilder.computeTimeOfDayGreeting(DateTime(2026, 1, 1, 22, 0)),
        equals('Hello'),
      );
      expect(
        OllamaPromptBuilder.computeTimeOfDayGreeting(DateTime(2026, 1, 1, 4, 59)),
        equals('Hello'),
      );
    });

    test('builds exact single-line pipe-delimited headers', () {
      final interviewHeader = OllamaPromptBuilder.buildInterviewSystemHeader(
        now: DateTime(2026, 1, 1, 9, 30),
        type: 'Technical',
        eduCourse: 'B.Tech (CSE)',
        role: 'Flutter Developer',
        company: 'Google',
        experience: 'Fresher',
        skills: const ['Flutter', 'Dart'],
        difficulty: 'Intermediate',
        language: 'English',
      );
      expect(
        interviewHeader,
        equals(
          'Mode: Interview | Greeting: Good morning | Type: Technical | Edu: B.Tech (CSE) | Role: Flutter Developer | Company: Google | Exp: Fresher | Skills: Flutter, Dart | Diff: Intermediate | Lang: English',
        ),
      );

      final conversationHeader =
          OllamaPromptBuilder.buildConversationSystemHeader(
        now: DateTime(2026, 1, 1, 18, 15),
        topic: 'Travel',
        personality: 'Friendly',
        style: 'Normal Conversation',
        goal: 'Fluency & Confidence',
        correctionMode: 'Correct Important Mistakes',
        responseStyle: 'Natural Conversation',
        difficulty: 'Beginner',
        language: 'English',
      );
      expect(
        conversationHeader,
        equals(
          'Mode: Conversation | Greeting: Good evening | Topic: Travel | Personality: Friendly | Style: Normal Conversation | Goal: Fluency & Confidence | Correction: Correct Important Mistakes | ResponseStyle: Natural Conversation | Diff: Beginner | Lang: English',
        ),
      );
    });

    test('keeps 6-message sliding window while retaining full question ledger', () {
      final history = <TranscriptMessage>[
        const TranscriptMessage(
          id: '1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Good morning! What is state management in Flutter?',
          timestamp: '09:00 AM',
        ),
        const TranscriptMessage(
          id: '2',
          isAi: false,
          senderName: 'You',
          text: 'It manages UI state cleanly.',
          timestamp: '09:01 AM',
        ),
        const TranscriptMessage(
          id: '3',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Nice. How does GetX compare to BLoC?',
          timestamp: '09:01 AM',
        ),
        const TranscriptMessage(
          id: '4',
          isAi: false,
          senderName: 'You',
          text: 'GetX is concise while BLoC is event-driven.',
          timestamp: '09:02 AM',
        ),
        const TranscriptMessage(
          id: '5',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Good point. How do you handle dependency injection?',
          timestamp: '09:02 AM',
        ),
        const TranscriptMessage(
          id: '6',
          isAi: false,
          senderName: 'You',
          text: 'Using bindings and lazyPut.',
          timestamp: '09:03 AM',
        ),
        const TranscriptMessage(
          id: '7',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Great. What about unit testing controllers?',
          timestamp: '09:03 AM',
        ),
      ];

      final window = OllamaPromptBuilder.buildSlidingWindowMessages(
        history,
        currentUserInput: 'We isolate dependencies in setUp.',
      );
      expect(window.length, equals(6));
      expect(window.first['content'], contains('How does GetX compare to BLoC?'));
      expect(window.last['content'], equals('We isolate dependencies in setUp.'));

      final headerWithLedger = OllamaPromptBuilder.appendQuestionLedger(
        'Mode: Interview',
        history,
      );
      expect(
        headerWithLedger,
        contains(
          '\nAlready Asked (Do not repeat): What is state management in Flutter? | How does GetX compare to BLoC? | How do you handle dependency injection? | What about unit testing controllers?',
        ),
      );
    });

    test('sanitizes markdown and trims after first question mark', () {
      const raw = '**Great** answer! #Summary: Let us dig *deeper*. What is an Isolate? And how does Event Loop work?';
      final sanitized = OllamaPromptBuilder.sanitizeModelReply(raw);
      expect(
        sanitized,
        equals('Great answer! Summary: Let us dig deeper. What is an Isolate?'),
      );
    });

    test('streams sentences incrementally and stops at first question mark', () {
      final buf = OllamaSentenceStreamBuffer();
      final emitted = <String>[];

      emitted.addAll(buf.addChunk('**Well** explained. '));
      emitted.addAll(buf.addChunk('How does *async*'));
      emitted.addAll(buf.addChunk(' await work? Second question?'));

      expect(emitted, equals([
        'Well explained.',
        'How does async await work?',
      ]));
      expect(buf.reachedQuestionBoundary, isTrue);
      expect(buf.flushRemainder(), isNull);
      expect(
        buf.fullSanitizedReply,
        equals('Well explained. How does async await work?'),
      );
    });

    test('detects refusal inputs, tracks imperative prompts, and catches paraphrased duplicates', () {
      expect(
        OllamaPromptBuilder.isRefusalOrSkipInput("I don't want to tell you"),
        isTrue,
      );
      expect(
        OllamaPromptBuilder.isRefusalOrSkipInput('I will not give a detailed answer to you'),
        isTrue,
      );
      expect(
        OllamaPromptBuilder.isRefusalOrSkipInput('I used Clean Architecture with BLoC.'),
        isFalse,
      );

      final history = <TranscriptMessage>[
        const TranscriptMessage(
          id: '1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Good morning. Tell me about state management in Flutter.',
          timestamp: '09:00 AM',
        ),
        const TranscriptMessage(
          id: '2',
          isAi: false,
          senderName: 'You',
          text: "I don't want to tell you.",
          timestamp: '09:01 AM',
        ),
        const TranscriptMessage(
          id: '3',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Understood. How does Dart handle isolates and concurrency?',
          timestamp: '09:01 AM',
        ),
      ];

      final asked = OllamaPromptBuilder.extractAskedQuestions(history);
      expect(asked.length, equals(2));
      expect(asked.first, contains('Tell me about state management in Flutter.'));

      final dupMatch = OllamaPromptBuilder.findDuplicateAskedQuestion(
        'Okay, no problem. Can you explain how Dart handles isolates and concurrency?',
        history,
      );
      expect(dupMatch, isNotNull);

      final nonDupMatch = OllamaPromptBuilder.findDuplicateAskedQuestion(
        'Got it. How do you optimize SQLite database queries on desktop?',
        history,
      );
      expect(nonDupMatch, isNull);
    });
  });

  group('AiService Ollama Payload & Evaluation Tests', () {
    test('streams NDJSON live chat with keep_alive=-1 and exact options', () async {
      Map<String, dynamic>? capturedBody;
      String? capturedPath;

      final ai = AiService();
      ai.allowNetworkInTest = true;
      ai.setDio(Dio()
        ..httpClientAdapter = _MockOllamaAdapter((options) async {
          capturedPath = options.uri.toString();
          capturedBody = jsonDecode(options.data as String) as Map<String, dynamic>;
          final ndjson = [
            jsonEncode({'message': {'content': 'Good **answer**. '}, 'done': false}),
            jsonEncode({'message': {'content': 'Why use *isolates*? Extra?'}, 'done': true}),
          ].join('\n');
          return ResponseBody.fromString(ndjson, 200);
        }));
      Get.put<AiService>(ai);
      ai.initSync();

      final sessionCtrl = SessionController();
      Get.put<SessionController>(sessionCtrl);

      final sentences = <String>[];
      final fullReply = await ai.generateSessionReply(
        userInput: 'Dart runs on an event loop.',
        transcriptHistory: const [],
        sessionController: sessionCtrl,
        onSentence: sentences.add,
      );

      expect(capturedPath, equals('http://localhost:11434/api/chat'));
      expect(capturedBody?['model'], equals('darshan-interviewer-v2'));
      expect(capturedBody?['stream'], isTrue);
      expect(capturedBody?['keep_alive'], equals(-1));
      expect(capturedBody?['options'], equals({
        'temperature': 0.6,
        'top_p': 0.9,
        'repeat_penalty': 1.15,
        'num_ctx': 2048,
        'num_predict': 110,
      }));

      expect(sentences, equals(['Good answer.', 'Why use isolates?']));
      expect(fullReply, equals('Good answer. Why use isolates?'));
    });

    test('retries once and pivots topic when refusal input causes a repeated question', () async {
      int callCount = 0;
      final capturedPrompts = <String>[];

      final ai = AiService();
      ai.allowNetworkInTest = true;
      ai.setDio(Dio()
        ..httpClientAdapter = _MockOllamaAdapter((options) async {
          callCount++;
          final body = jsonDecode(options.data as String) as Map<String, dynamic>;
          final sys = (body['messages'] as List).first['content'] as String;
          capturedPrompts.add(sys);

          final replyText = callCount == 1
              ? 'Okay. How does GetX compare to BLoC?' // repeats turn 1!
              : 'Fair enough. How do you design unit tests for Dart services?';
          return ResponseBody.fromString(
            jsonEncode({
              'message': {'content': replyText},
              'done': true,
            }),
            200,
          );
        }));
      Get.put<AiService>(ai);
      ai.initSync();

      final sessionCtrl = SessionController();
      Get.put<SessionController>(sessionCtrl);

      final history = <TranscriptMessage>[
        const TranscriptMessage(
          id: 'a1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'How does GetX compare to BLoC?',
          timestamp: '10:00 AM',
        ),
        const TranscriptMessage(
          id: 'u1',
          isAi: false,
          senderName: 'You',
          text: 'They manage state differently.',
          timestamp: '10:01 AM',
        ),
      ];

      bool resetCalled = false;
      final streamedSentences = <String>[];
      final finalReply = await ai.generateSessionReply(
        userInput: "I don't want to tell you.",
        transcriptHistory: history,
        sessionController: sessionCtrl,
        onResetStream: () {
          resetCalled = true;
          streamedSentences.clear();
        },
        onSentence: streamedSentences.add,
      );

      expect(callCount, equals(2));
      expect(resetCalled, isTrue);
      expect(capturedPrompts.first, contains('User declined or skipped the previous question'));
      expect(capturedPrompts.last, contains('CRITICAL: You just repeated'));
      expect(
        finalReply,
        equals('Fair enough. How do you design unit tests for Dart services?'),
      );
      expect(
        streamedSentences,
        equals(['Fair enough.', 'How do you design unit tests for Dart services?']),
      );
    });

    test('sends post-session evaluation JSON request and applies safe numeric fallbacks', () async {
      Map<String, dynamic>? capturedBody;

      final ai = AiService();
      ai.allowNetworkInTest = true;
      ai.setDio(Dio()
        ..httpClientAdapter = _MockOllamaAdapter((options) async {
          capturedBody = jsonDecode(options.data as String) as Map<String, dynamic>;
          final evalPayload = jsonEncode({
            'overall_score': 84.5,
            'confidence_score': 88.0,
            'communication_score': 82.0,
            // omit remaining 8 sub-scores to test fallback to overall_score
            'summary': 'Strong fundamentals with room for STAR structure.',
            'feedback': [
              {
                'feedback_type': 'Strength',
                'title': 'Clear Concepts',
                'description': 'Explained async and state patterns well.',
              },
              {
                'feedback_type': 'Improvement',
                'title': 'Quantify Impact',
                'description': 'Add concrete metrics from past projects.',
              },
              {
                'feedback_type': 'Tip',
                'title': 'STAR Method',
                'description': 'Frame behavioral answers using Situation, Task, Action, Result.',
              },
            ],
          });
          return ResponseBody.fromString(
            jsonEncode({
              'message': {'role': 'assistant', 'content': evalPayload},
              'done': true,
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }));
      Get.put<AiService>(ai);
      ai.initSync();

      final result = await ai.generateSessionEvaluation(
        transcriptHistory: const [
          TranscriptMessage(
            id: 'a1',
            isAi: true,
            senderName: 'DuTalk AI',
            text: 'How do you manage state in Flutter?',
            timestamp: '10:00 AM',
          ),
          TranscriptMessage(
            id: 'u1',
            isAi: false,
            senderName: 'You',
            text: 'I use GetX and clean separation of concerns.',
            timestamp: '10:01 AM',
          ),
        ],
        module: PracticeModule.mockInterview,
        role: 'Flutter Developer',
        interviewType: InterviewType.technical,
        targetCompany: 'Acme',
        difficulty: DifficultyLevel.intermediate,
      );

      expect(capturedBody?['model'], equals('darshan-interviewer-v2'));
      expect(capturedBody?['stream'], isFalse);
      expect(capturedBody?['format'], equals('json'));
      expect(capturedBody?['keep_alive'], equals(-1));
      expect(capturedBody?['options'], equals({
        'temperature': 0.2,
        'repeat_penalty': 1.15,
        'num_ctx': 2048,
        'num_predict': 550,
      }));

      final messages = capturedBody?['messages'] as List;
      expect(
        messages.first['content'],
        equals('Mode: Evaluate_Interview | Role: Flutter Developer | Type: Technical | Company: Acme | Diff: Intermediate'),
      );
      expect(messages.last['content'], startsWith('Transcript:\n'));

      final scores = result.resolvedDecimalScores(PracticeModule.mockInterview);
      expect(scores.length, equals(11));
      expect(scores['overall_score'], equals(84.5));
      expect(scores['confidence_score'], equals(88.0));
      expect(scores['technical_knowledge_score'], equals(84.5)); // fallback!
      expect(scores['response_relevance_score'], equals(84.5)); // fallback!

      final fb = result.resolvedFeedbackItems();
      expect(fb.length, equals(3));
      expect(fb.map((e) => e.feedbackType).toList(), equals(['Strength', 'Improvement', 'Tip']));
    });
  });

  group('TtsService Queue & Tracking DB Tests', () {
    test('enqueues multiple sentences without cancelling prior ones', () async {
      final tts = TtsService();
      Get.put<TtsService>(tts);
      tts.initSync();

      await tts.enqueueSentence('First sentence.', utteranceId: 'u1');
      await tts.enqueueSentence('Second sentence.', utteranceId: 'u1');
      await tts.enqueueSentence('Final question?', utteranceId: 'u1');

      expect(tts.isPlaying.value, isTrue);
      expect(tts.pendingQueueLength, equals(2));
      await tts.stop();
      expect(tts.pendingQueueLength, equals(0));
      expect(tts.isPlaying.value, isFalse);
    });

    test('persists live session, Q/A response time, 11 decimal scores, feedback, and student tracking query', () async {
      await AppDatabase.instance.init(inMemory: true);
      final dbService = AppDatabaseService();
      Get.put<AppDatabaseService>(dbService, permanent: true);

      await AppDatabase.instance.userProfileDao.insertOrUpdateProfile(
        const ProfileModel(
          fullName: 'Viraj Patel',
          programme: 'B.Tech (CSE)',
          enrollmentNo: '23010101234',
          semester: '6',
          batch: 'B1',
          rollNo: '12',
        ),
      );

      final start = DateTime(2026, 11, 26, 10, 0, 0);
      const sessionId = 'sess_track_1';
      await dbService.upsertTrackedSession(
        SessionRecord(
          id: sessionId,
          userId: 1,
          enrollmentNo: '23010101234',
          module: PracticeModule.englishConversation,
          title: 'Travel Conversation',
          status: 'active',
          startedAt: start,
          typeOrTopic: 'Travel',
          roleOrPersonality: 'Friendly',
          companyOrStyle: 'Normal Conversation',
          difficulty: 'Intermediate',
          language: 'English',
          educationOrGoal: 'Fluency & Confidence',
        ),
      );

      await dbService.saveSessionSkills(sessionId, const [
        SessionSkillRecord(
          sessionId: sessionId,
          skillName: 'Communication',
          skillCategory: 'soft',
        ),
      ]);

      await dbService.recordSessionQuestion(
        SessionQuestionRecord(
          id: 'q1',
          sessionId: sessionId,
          questionIndex: 1,
          questionText: 'Where did you travel recently?',
          askedAt: start.add(const Duration(seconds: 2)),
        ),
      );
      await dbService.recordSessionAnswer(
        SessionAnswerRecord(
          id: 'a1',
          sessionId: sessionId,
          questionId: 'q1',
          answerText: 'I visited Udaipur last month.',
          responseTimeSeconds: 3.45,
          answeredAt: start.add(const Duration(seconds: 12)),
        ),
      );
      await dbService.recordSessionMessage(
        SessionMessageRecord(
          id: 'm1',
          sessionId: sessionId,
          role: 'assistant',
          content: 'Where did you travel recently?',
          createdAt: start.add(const Duration(seconds: 2)),
        ),
      );
      await dbService.recordSessionMessage(
        SessionMessageRecord(
          id: 'm2',
          sessionId: sessionId,
          role: 'user',
          content: 'I visited Udaipur last month.',
          createdAt: start.add(const Duration(seconds: 12)),
        ),
      );

      final end = start.add(const Duration(minutes: 4, seconds: 15));
      await dbService.completeTrackedSession(
        sessionId,
        endedAt: end,
        durationSeconds: 255,
      );

      final scores = EvaluationScoreColumns.normalizeScores(
        {'overall_score': 86.5, 'grammar_score': 89.0},
        PracticeModule.englishConversation,
      );
      await dbService.saveSessionReviewAndFeedback(
        review: SessionReviewRecord(
          id: 'rev_1',
          sessionId: sessionId,
          module: PracticeModule.englishConversation,
          summary: 'Natural conversational flow with good grammar.',
          scores: scores,
          createdAt: end,
        ),
        feedbackItems: const [
          ReviewFeedbackEntry(
            feedbackType: 'Strength',
            title: 'Natural Pacing',
            description: 'Spoke clearly with minimal hesitation.',
          ),
          ReviewFeedbackEntry(
            feedbackType: 'Improvement',
            title: 'Expand Details',
            description: 'Add two supporting details per answer.',
          ),
          ReviewFeedbackEntry(
            feedbackType: 'Tip',
            title: 'Use Connectors',
            description: 'Link ideas with furthermore or however.',
          ),
        ],
      );

      final tracked = await dbService.getCompletedSessionsByStudent(
        enrollmentNo: '23010101234',
      );
      expect(tracked.length, equals(1));
      expect(tracked.first.status, equals('completed'));
      expect(tracked.first.durationSeconds, equals(255));
      expect(tracked.first.scores.length, equals(11));
      expect(tracked.first.scores['overall_score'], equals(86.5));
      expect(tracked.first.scores['grammar_score'], equals(89.0));
      expect(tracked.first.scores['filler_word_score'], equals(86.5));
      expect(tracked.first.feedbackItems.length, equals(3));

      final answers =
          await dbService.practiceTrackingDao.getAnswersBySessionId(sessionId);
      expect(answers.first.responseTimeSeconds, equals(3.45));
    });
  });
}
