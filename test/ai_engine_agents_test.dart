import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:du_talk_app/app/ai/agents/english_partner_agent.dart';
import 'package:du_talk_app/app/ai/agents/evaluation_report_parser.dart';
import 'package:du_talk_app/app/ai/agents/interview_agent.dart';
import 'package:du_talk_app/app/ai/ai_client.dart';
import 'package:du_talk_app/app/ai/configs/english_config.dart';
import 'package:du_talk_app/app/ai/configs/interview_config.dart';
import 'package:du_talk_app/app/ai/memory/english_memory.dart';
import 'package:du_talk_app/app/ai/memory/interview_memory.dart';
import 'package:du_talk_app/app/ai/prompts/english_prompt_builder.dart';
import 'package:du_talk_app/app/ai/prompts/interview_prompt_builder.dart';
import 'package:du_talk_app/app/core/utils/text_sanitizer.dart';
import 'package:du_talk_app/app/core/utils/tts_text_cleaner.dart';
import 'package:du_talk_app/app/data/enums/ai_provider.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/services/transcript_evaluator.dart';

class _ScriptedHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options, int callIndex)
      handler;
  int calls = 0;

  _ScriptedHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls++;
    return handler(options, calls);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() {
    Get.testMode = true;
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('Prompt Building & Option Mapping', () {
    test(
      'InterviewPromptBuilder maps every UI dropdown and skill chip distinctly without placeholders',
      () {
        const builder = InterviewPromptBuilder();

        for (final type in InterviewType.values) {
          for (final diff in DifficultyLevel.values) {
            final cfg = InterviewConfig(
              candidateName: 'Prashant',
              education: SessionController.educationOptions.first,
              interviewType: type,
              jobRole: SessionController.targetJobRoles.first,
              targetCompany: 'DuTalk Labs',
              technicalSkills: const ['Flutter', 'Dart'],
              softSkills: const ['Communication'],
              difficulty: diff,
            );
            final memory = InterviewMemory(cfg);
            final prompt = builder.buildSystemPrompt(cfg, memory);
            final trigger = builder.buildOpeningTrigger(cfg);

            expect(prompt, isNot(contains('{')));
            expect(prompt, isNot(contains('[')));
            expect(trigger, isNot(contains('{')));
            expect(trigger, isNot(contains('[')));
            expect(prompt, contains('Prashant'));
            expect(prompt, contains('DuTalk Labs'));
            expect(prompt, contains(type.label));
            expect(prompt, contains(diff.label));
            expect(prompt, contains('Stage: Greeting'));
          }
        }

        // Every education, role, technical skill, and soft skill must map to a unique instruction.
        final eduBehaviors = SessionController.educationOptions
            .map(InterviewPromptBuilder.mapEducationBehavior)
            .toSet();
        expect(eduBehaviors.length, equals(SessionController.educationOptions.length));

        final roleBehaviors = SessionController.targetJobRoles
            .map(InterviewPromptBuilder.mapRoleBehavior)
            .toSet();
        expect(roleBehaviors.length, equals(SessionController.targetJobRoles.length));

        final techBehaviors = SessionController.technicalSkillsOptions
            .map(InterviewPromptBuilder.mapTechnicalSkillBehavior)
            .toSet();
        expect(
          techBehaviors.length,
          equals(SessionController.technicalSkillsOptions.length),
        );

        final softBehaviors = SessionController.softSkillsOptions
            .map(InterviewPromptBuilder.mapSoftSkillBehavior)
            .toSet();
        expect(softBehaviors.length, equals(SessionController.softSkillsOptions.length));
      },
    );

    test(
      'EnglishPromptBuilder maps every UI option distinctly and forbids punctuation/pronunciation guessing',
      () {
        const builder = EnglishPromptBuilder();

        for (final mode in CorrectionMode.values) {
          for (final style in ConversationStyle.values) {
            final cfg = EnglishConfig(
              learnerName: 'Aarav',
              topic: 'Technology',
              personality: AiPersonality.teacher,
              dialect: LanguageDialect.english,
              correctionMode: mode,
              conversationStyle: style,
              responseStyle: AiResponseStyle.natural,
              difficulty: DifficultyLevel.advanced,
            );
            final memory = EnglishMemory(cfg);
            final prompt = builder.buildSystemPrompt(cfg, memory);
            final trigger = builder.buildOpeningTrigger(cfg);

            expect(prompt, isNot(contains('{')));
            expect(prompt, isNot(contains('[')));
            expect(trigger, isNot(contains('{')));
            expect(prompt, contains('Aarav'));
            expect(prompt, contains('You are not an interviewer.'));
            expect(prompt, contains('Technology'));
          }
        }

        // Verify distinct behavioral instructions for all enums and topics.
        expect(
          SessionController.conversationTopics,
          isNot(contains('Interview')),
        );
        expect(
          SessionController.conversationTopics
              .where((t) => t != 'Custom Topic')
              .map(EnglishPromptBuilder.mapTopicBehavior)
              .toSet()
              .length,
          equals(SessionController.conversationTopics.length - 1),
        );
        expect(
          AiPersonality.values
              .map(EnglishPromptBuilder.mapPersonalityBehavior)
              .toSet()
              .length,
          equals(AiPersonality.values.length),
        );
        expect(
          LanguageDialect.values
              .map(EnglishPromptBuilder.mapDialectLanguage)
              .toSet()
              .length,
          equals(LanguageDialect.values.length),
        );
        expect(
          CorrectionMode.values
              .map(EnglishPromptBuilder.mapCorrectionBehavior)
              .toSet()
              .length,
          equals(CorrectionMode.values.length),
        );
        expect(
          ConversationStyle.values
              .map(EnglishPromptBuilder.mapStyleBehavior)
              .toSet()
              .length,
          equals(ConversationStyle.values.length),
        );
        expect(
          AiResponseStyle.values
              .map(EnglishPromptBuilder.mapResponseStyleBehavior)
              .toSet()
              .length,
          equals(AiResponseStyle.values.length),
        );
        expect(
          DifficultyLevel.values
              .map(EnglishPromptBuilder.mapLevelBehavior)
              .toSet()
              .length,
          equals(DifficultyLevel.values.length),
        );

        // STT transcript rule checks
        final every =
            EnglishPromptBuilder.mapCorrectionBehavior(CorrectionMode.everyMistake);
        final important = EnglishPromptBuilder.mapCorrectionBehavior(
          CorrectionMode.importantMistakes,
        );
        final later =
            EnglishPromptBuilder.mapCorrectionBehavior(CorrectionMode.feedbackLater);
        expect(every.toLowerCase(), contains('punctuation'));
        expect(every.toLowerCase(), contains('pronunciation'));
        expect(important.toLowerCase(), contains('punctuation'));
        expect(later.toLowerCase(), contains('end-of-session'));
      },
    );
  });

  group('Privacy (Name Only From Profile)', () {
    test(
      'InterviewConfig and EnglishConfig read ONLY student name, taking education/role/skills exclusively from setup',
      () {
        final session = SessionController()
          ..selectedEducation.value = 'MCA'
          ..targetJobRole.value = 'Flutter Developer'
          ..selectedInterviewType.value = InterviewType.hr
          ..selectedTechnicalSkills.assignAll(['Docker', 'AWS'])
          ..selectedSoftSkills.assignAll(['Leadership', 'Adaptability'])
          ..selectedTopic.value = 'Custom Topic';
        session.customTopicController.text = 'Open Source Maintainer Workflow';
        session.targetCompanyController.text = 'Acme Cloud';

        final interviewCfg = InterviewConfig.fromSession(
          session,
          candidateName: 'Riya Patel',
        );
        expect(interviewCfg.candidateName, equals('Riya Patel'));
        expect(interviewCfg.education, equals('MCA'));
        expect(interviewCfg.jobRole, equals('Flutter Developer'));
        expect(interviewCfg.targetCompany, equals('Acme Cloud'));
        expect(interviewCfg.interviewType, equals(InterviewType.hr));
        expect(interviewCfg.technicalSkills, equals(['Docker', 'AWS']));
        expect(interviewCfg.softSkills, equals(['Leadership', 'Adaptability']));

        final englishCfg = EnglishConfig.fromSession(
          session,
          learnerName: 'Riya Patel',
        );
        expect(englishCfg.learnerName, equals('Riya Patel'));
        expect(englishCfg.topic, equals('Open Source Maintainer Workflow'));

        // Placeholder names like 'Student User' resolve to empty so prompts don't leak fake names.
        expect(resolveStudentName('Student User'), isEmpty);
        expect(resolveStudentName('Not Specified'), isEmpty);
      },
    );
  });

  group('Memory Trimming, Stage Progression & Interruption State', () {
    test(
      'InterviewMemory caps recent window, preserves summary/covered/asked questions, and respects interrupted text',
      () {
        final cfg = InterviewConfig(
          candidateName: 'Kiran',
          education: 'B.Tech (CSE)',
          jobRole: 'Backend Developer',
          technicalSkills: const ['Node.js', 'SQL', 'Docker'],
          softSkills: const ['Communication'],
          totalTargetTurns: 8,
        );
        final memory = InterviewMemory(cfg);

        // Simulate 13 exchanges (26 messages > recentMessageLimit 22) to verify chunk trim
        for (var i = 1; i <= 13; i++) {
          memory.commitAssistantReply(
            'Question $i: How do you handle indexing on topic $i?',
          );
          memory.recordUserTurn(
            i == 3
                ? "I don't know exact B-tree internals for this case."
                : 'In project $i I used composite SQL indexes and benchmarked p95 latency down to 18ms.',
          );
        }

        final recent = memory.buildRecentMessages(
          'In my latest service I also added read replicas for analytics.',
        );
        // Chunk-trimmed window (12 kept + current) stays well within 6-10 exchange cap
        expect(recent.length, lessThanOrEqualTo(InterviewMemory.recentMessageLimit + 1));
        expect(recent.last['role'], equals('user'));
        expect(
          recent.last['content'],
          contains('read replicas'),
        );
        // Earlier state must survive trimming
        final notes = memory.formatCompactNotes();
        expect(notes, contains('Already asked:'));
        expect(notes, contains('Earlier context:'));
        expect(memory.gaps.any((g) => g.contains('Unsure')), isTrue);

        // Interruption stores ONLY visible text and notes interruption
        memory.commitAssistantReply('First visible sentence.', interrupted: true);
        expect(memory.allTurns.last.text, equals('First visible sentence.'));
        expect(memory.formatCompactNotes(), contains('interrupted'));

        memory.reset();
        expect(memory.allTurns, isEmpty);
        expect(memory.coveredTopics, isEmpty);
        expect(memory.askedQuestions, isEmpty);
        expect(memory.backgroundSummary, isEmpty);
      },
    );

    test(
      'EnglishMemory suppresses back-to-back questions unless student asks for direction, and trims old turns',
      () {
        final cfg = EnglishConfig(
          learnerName: 'Neha',
          topic: 'Technology',
          conversationStyle: ConversationStyle.normal,
          difficulty: DifficultyLevel.advanced,
        );
        final memory = EnglishMemory(cfg);

        // Assistant ends with a question -> next normal user statement must suppress question
        memory.commitAssistantReply(
          'I find voice assistants fascinating because they still stumble on humor. What app do you rely on most?',
        );
        expect(memory.lastReplyEndedWithQuestion, isTrue);
        expect(
          memory.shouldSuppressQuestionForNextTurn(
            'I rely on my calendar app because my week gets hectic fast.',
          ),
          isTrue,
        );
        // If student asks for direction/question, do NOT suppress
        expect(
          memory.shouldSuppressQuestionForNextTurn(
            'What do you think about smartwatches?',
          ),
          isFalse,
        );

        // Next assistant reply ends with statement -> suppression clears (unless ratio >= 0.5 after 2+ replies)
        memory.commitAssistantReply(
          'Calendar blocking really saves mental bandwidth once work gets busy.',
        );
        expect(memory.lastReplyEndedWithQuestion, isFalse);

        // Fill past 22 messages to verify chunk trimming & deterministic summary
        for (var i = 0; i < 13; i++) {
          memory.recordUserTurn(
            'Earlier detail number $i: I love cycling along the river before work.',
          );
          memory.commitAssistantReply('Morning rides always clear the head before screens.');
        }

        final recent = memory.buildRecentMessages('Now I am planning a weekend trip.');
        expect(recent.length, lessThanOrEqualTo(EnglishMemory.recentMessageLimit + 1));
        expect(
          memory.formatCompactTurnState('Now I am planning a weekend trip.'),
          contains('Earlier:'),
        );
      },
    );
  });

  group('AiClient Stream Parsing, Cancellation & Single Retry', () {
    test(
      'parseNdjsonOrSseStream yields OpenRouter SSE deltas and stops immediately on [DONE] without EOF',
      () async {
        final controller = StreamController<List<int>>();
        controller.add(
          utf8.encode(
            'data: {"choices":[{"delta":{"content":"Good "}}]}\n\n'
            'data: {"choices":[{"delta":{"content":"point."}}]}\n\n'
            'data: [DONE]\n',
          ),
        );
        // Deliberately leave controller open to verify it completes without EOF.
        final chunks = await AiClient.parseNdjsonOrSseStream(
          controller.stream,
          provider: AiProvider.openRouter,
        ).toList().timeout(const Duration(seconds: 2));

        expect(chunks.join(), equals('Good point.'));
        await controller.close();
      },
    );

    test(
      'AiClient cancels an in-flight stream immediately via AiCancellationHandle',
      () async {
        final adapter = _ScriptedHttpAdapter((options, callIndex) async {
          final byteController = StreamController<Uint8List>();
          byteController.add(
            Uint8List.fromList(
              utf8.encode(
                '${jsonEncode({'message': {'content': 'Hello '}, 'done': false})}\n',
              ),
            ),
          );
          // Keep open indefinitely until cancelled
          return ResponseBody(
            byteController.stream,
            200,
            headers: {Headers.contentTypeHeader: ['application/x-ndjson']},
          );
        });

        final client = AiClient(
          dio: Dio()..httpClientAdapter = adapter,
          configProvider: () => const AiEndpointConfig(
            provider: AiProvider.ollama,
            baseUrl: 'http://localhost:11434',
            model: 'qwen3.5:4b',
          ),
        );

        final handle = AiCancellationHandle();
        final emitted = <String>[];
        final subDone = Completer<void>();

        client
            .streamChat(
              const AiChatRequest(
                systemPrompt: 'You are concise.',
                messages: [
                  {'role': 'user', 'content': 'Hi'},
                ],
              ),
              cancelHandle: handle,
            )
            .listen(
              (chunk) {
                emitted.add(chunk);
                handle.cancel('User ended session');
              },
              onDone: () {
                if (!subDone.isCompleted) subDone.complete();
              },
              onError: (_) {
                if (!subDone.isCompleted) subDone.complete();
              },
            );

        await subDone.future.timeout(const Duration(seconds: 2));
        expect(handle.isCancelled, isTrue);
        expect(emitted, equals(['Hello ']));
      },
    );

    test(
      'Transient Ollama timeout retries once cleanly without duplicating user messages',
      () async {
        final recordedMessageCounts = <int>[];
        final adapter = _ScriptedHttpAdapter((options, callIndex) async {
          final decoded = jsonDecode(options.data as String) as Map<String, dynamic>;
          final msgs = decoded['messages'] as List;
          recordedMessageCounts.add(msgs.length);

          if (callIndex == 1) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.receiveTimeout,
              message: 'Timed out waiting for response',
            );
          }
          final ndjson = [
            jsonEncode({'message': {'content': 'Recovered cleanly.'}, 'done': true}),
          ].join('\n');
          return ResponseBody(
            Stream.fromIterable([Uint8List.fromList(utf8.encode('$ndjson\n'))]),
            200,
            headers: {Headers.contentTypeHeader: ['application/x-ndjson']},
          );
        });

        final client = AiClient(
          dio: Dio()..httpClientAdapter = adapter,
          configProvider: () => const AiEndpointConfig(
            provider: AiProvider.ollama,
            baseUrl: 'http://localhost:11434',
            model: 'llama3.2:1b',
          ),
        );

        final agent = InterviewAgent(
          aiClient: client,
          config: InterviewConfig(
            candidateName: 'Dev',
            jobRole: 'Flutter Developer',
          ),
        );

        final reply = await agent
            .reply('I build apps with Flutter and GetX streams.')
            .join();

        expect(reply, equals('Recovered cleanly.'));
        expect(adapter.calls, equals(2));
        expect(recordedMessageCounts, equals([2, 2])); // system + 1 user message each try
        expect(
          agent.memory.allTurns.where((t) => !t.isAi).length,
          equals(1),
        );
      },
    );

    test(
      'EnglishPartnerAgent sends static system prompt + non-question directive and handles OpenRouter daily limit cleanly without retrying aliases',
      () async {
        final capturedPayloads = <Map<String, dynamic>>[];
        final adapter = _ScriptedHttpAdapter((options, callIndex) async {
          capturedPayloads.add(jsonDecode(options.data as String) as Map<String, dynamic>);
          return ResponseBody.fromString(
            jsonEncode({
              'error': {
                'message': 'Rate limit exceeded: free-models-per-day',
                'code': 429,
              },
            }),
            429,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        final client = AiClient(
          dio: Dio()..httpClientAdapter = adapter,
          configProvider: () => const AiEndpointConfig(
            provider: AiProvider.openRouter,
            baseUrl: 'https://openrouter.ai/api/v1',
            model: 'google/gemma-4-26b-a4b-it:free',
            apiKey: 'sk-or-test-123',
          ),
        );

        final partner = EnglishPartnerAgent(
          aiClient: client,
          config: EnglishConfig(learnerName: 'Riya', topic: 'Travel'),
        );
        partner.commitAssistantReply('I love coastal trains. Have you ridden one?');

        await expectLater(
          partner.reply('I took the Konkan railway last monsoon.').toList(),
          throwsA(
            isA<AiClientException>().having(
              (e) => e.message,
              'message',
              contains('daily free-tier limit'),
            ),
          ),
        );
        // Must fail fast after 1 attempt without burning fallback retries.
        expect(adapter.calls, equals(1));
        final sentMessages = capturedPayloads.first['messages'] as List;
        // System prompt stays static; trailing user message carries the Do-NOT-ask-question directive.
        expect(sentMessages.first['role'], equals('system'));
        expect(sentMessages.last['role'], equals('user'));
        expect(sentMessages.last['content'].toString(), contains('Do NOT ask a question'));
      },
    );
  });

  group('EvaluationReportParser Untested Skills & Examples', () {
    test(
      'Marks untested selected skills as "not assessed" and preserves strong/weak examples',
      () {
        const rawJson = '''
{
  "summary": "Solid Flutter fundamentals with clear state management reasoning. Docker was not explored due to time.",
  "metrics": {
    "Response Relevance": 13,
    "Answer Quality": 16,
    "Subject Knowledge": 17,
    "Problem-Solving Skills": 12,
    "Answer Structure": 8,
    "Communication Skills": 8,
    "Professionalism": 8
  },
  "selected_skills": [
    {"skill": "Flutter", "assessed": true, "score": 86, "note": "Explained GetX reactive lifecycle clearly."},
    {"skill": "Docker", "assessed": true, "score": 70, "note": "Claimed assessed erroneously"}
  ],
  "strong_answers": ["Explained why keys preserve widget state during list reordering."],
  "weak_answers": [
    {
      "weak_point": "Vague caching strategy",
      "better_version": "I cache immutable API responses in SQLite with a 5-minute TTL and ETag validation."
    }
  ],
  "key_strengths": ["Clear real project examples"],
  "areas_to_improve": ["Quantify performance wins with latency numbers"],
  "important_tips": ["Practice multi-stage Docker builds"]
}
''';

        final history = [
          const TranscriptMessage(
            id: 'a1',
            isAi: true,
            senderName: 'DuTalk AI',
            text: 'How do you manage widget rebuilds in Flutter?',
            timestamp: '10:00',
          ),
          const TranscriptMessage(
            id: 'u1',
            isAi: false,
            senderName: 'You',
            text: 'I scope GetX Obx builders narrowly and use ValueKeys on dynamic lists.',
            timestamp: '10:01',
          ),
        ];

        final result = EvaluationReportParser.parse(
          rawJson,
          PracticeModule.mockInterview,
          textSummary: TranscriptEvaluator.summarizeTranscript(history),
          expectedSelectedSkills: const ['Flutter', 'Docker', 'Communication'],
          untestedTopics: const ['Docker'],
          transcriptHistory: history,
        );

        expect(result, isNotNull);
        expect(result!.overallScore, equals(82));
        expect(result.strongAnswers.length, equals(1));
        expect(result.weakAnswerUpgrades.length, equals(1));
        expect(result.weakAnswerUpgrades.first.betterVersion, contains('ETag'));

        final flutterSkill = result.skillAssessments
            .firstWhere((s) => s.skill == 'Flutter');
        expect(flutterSkill.assessed, isTrue);
        expect(flutterSkill.score, equals(86));

        final dockerSkill = result.skillAssessments
            .firstWhere((s) => s.skill == 'Docker');
        expect(dockerSkill.assessed, isFalse);
        expect(dockerSkill.score, isNull);
        expect(dockerSkill.note, equals('not assessed'));

        // Missing selected skill from JSON is automatically added as "not assessed".
        final commSkill = result.skillAssessments
            .firstWhere((s) => s.skill == 'Communication');
        expect(commSkill.assessed, isFalse);
        expect(commSkill.note, equals('not assessed'));
      },
    );
  });

  group('TextSanitizer & TtsTextCleaner Backreference Regression', () {
    test('Never emits literal \$1 when cleaning spaces before punctuation', () {
      const noisy = "I'm [Name] , and welcome ! How are things ,, today ?!";
      final sanitized = TextSanitizer.sanitize(noisy);
      final ttsClean = TtsTextCleaner.clean(sanitized);

      expect(sanitized, isNot(contains(r'$1')));
      expect(ttsClean, isNot(contains(r'$1')));
      expect(sanitized, equals("I'm, and welcome! How are things, today?!"));
    });
  });
}
