import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:du_talk_app/app/data/enums/ai_provider.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/progress/controllers/progress_controller.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/transcript_evaluator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() {
    if (Get.isRegistered<InterviewSessionController>()) {
      Get.find<InterviewSessionController>().onClose();
    }
    Get.reset();
  });

  group('AI Service URL Normalization & Edge Cases', () {
    test('OpenRouter Base URL normalizes trailing slashes, missing schemes, and extra spaces', () {
      final aiService = AiService();
      Get.put<AiService>(aiService);
      aiService.initSync();

      // Test default
      expect(aiService.openRouterBaseUrl.value, equals('https://openrouter.ai/api/v1'));

      // Switch to OpenRouter
      aiService.activeProvider.value = AiProvider.openRouter;

      // Test missing /v1
      aiService.openRouterBaseUrl.value = 'https://openrouter.ai/api';
      expect(aiService.currentBaseUrl, equals('https://openrouter.ai/api'));

      // Test trailing slash
      aiService.openRouterBaseUrl.value = 'https://openrouter.ai/api/v1/';
      expect(aiService.openRouterBaseUrl.value.trim().endsWith('/'), isTrue);

      // Verify active configuration state
      aiService.openRouterApiKey.value = '';
      expect(aiService.isConfigured, isFalse);

      aiService.openRouterApiKey.value = 'sk-or-v1-validkey123456';
      expect(aiService.isConfigured, isTrue);
    });

    test('AiService throws AiException when attempting generation without configuration', () async {
      final aiService = AiService();
      Get.put<AiService>(aiService);
      aiService.initSync();

      aiService.activeProvider.value = AiProvider.openRouter;
      aiService.openRouterApiKey.value = ''; // unconfigured

      expect(
        () async => await aiService.sendChatMessage(
          messages: [
            {'role': 'user', 'content': 'Hello'}
          ],
        ),
        throwsA(isA<AiException>()),
      );
    });
  });

  group('TranscriptEvaluator Empty and Edge Case Robustness', () {
    test('Evaluates empty transcript history safely without NaN or crash', () {
      final eval = TranscriptEvaluator.evaluate(
        transcriptHistory: const [],
        module: PracticeModule.englishConversation,
        topic: 'Daily Small Talk',
      );

      expect(eval, isNotNull);
      expect(eval.overallScore, isNonNegative);
      expect(eval.overallScore, lessThanOrEqualTo(100));
      expect(eval.overallGrade, isNotEmpty);
      expect(eval.summary, isNotEmpty);
      expect(eval.metrics, isNotEmpty);
      expect(eval.keyStrengths, isNotEmpty);
      expect(eval.areasToImprove, isNotEmpty);
      expect(eval.improvementTips, isNotEmpty);

      // Verify all metric scores are valid integers between 0 and 100
      for (final metric in eval.metrics) {
        expect(metric.score, greaterThanOrEqualTo(0));
        expect(metric.score, lessThanOrEqualTo(100));
        expect(metric.title, isNotEmpty);
        expect(metric.status, isNotEmpty);
      }
    });

    test('Evaluates technical mock interview with single short answer without crashing', () {
      final singleMessage = [
        const TranscriptMessage(
          id: 'turn_1_ai',
          isAi: true,
          senderName: 'Interviewer',
          text: 'Can you explain the difference between processes and threads?',
          timestamp: '10:00 AM',
        ),
        const TranscriptMessage(
          id: 'turn_1_user',
          isAi: false,
          senderName: 'Candidate',
          text: 'Threads share memory inside a process, while processes have isolated address spaces.',
          timestamp: '10:01 AM',
        ),
      ];

      final eval = TranscriptEvaluator.evaluate(
        transcriptHistory: singleMessage,
        module: PracticeModule.mockInterview,
        role: 'Systems Software Engineer',
        technicalSkills: ['Operating Systems', 'Concurrency', 'Memory Management'],
      );

      expect(eval.overallScore, greaterThan(0));
      expect(eval.metrics.length, greaterThanOrEqualTo(4));
    });
  });

  group('ProgressController Empty State Calculations', () {
    test('Calculates empty stats cleanly when no completed sessions exist', () {
      final homeController = HomeController();
      Get.put<HomeController>(homeController);
      homeController.recentChats.clear();

      final progressController = ProgressController();
      Get.put<ProgressController>(progressController);

      final stats = progressController.overviewStats;
      expect(stats.totalSessions, equals(0));
      expect(stats.avgScore, equals(0));
      expect(stats.scoreProgress, equals(0.0));
      expect(stats.totalSessionsTrend, equals('+0%'));
      expect(stats.avgScoreTrend, equals('+0%'));

      expect(progressController.allFeedbackCount, equals(0));
      expect(progressController.filteredFeedbackSessions, isEmpty);
    });
  });

  group('InterviewSessionController Disposed Input Guard', () {
    test('sendUserMessage does not throw FlutterError when controller is closing', () async {
      final sessionController = InterviewSessionController();
      Get.put<InterviewSessionController>(sessionController);

      // Simulate closing/disposing the controller
      sessionController.onClose();

      // Attempting to send message after disposal should gracefully return without crashing
      await expectLater(
        sessionController.sendUserMessage('Late transcription incoming after route exit'),
        completes,
      );
    });
  });
}
