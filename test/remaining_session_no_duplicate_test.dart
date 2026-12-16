import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/data/database/app_database_service.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/progress/controllers/progress_controller.dart';
import 'package:du_talk_app/app/modules/review_feedback/controllers/review_feedback_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/evaluation_config.dart';
import 'package:du_talk_app/app/services/transcript_evaluator.dart' show SessionEvaluationResult;
import 'package:du_talk_app/app/services/tts_service.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';

class _ScriptedEvalAiService extends AiService {
  int evalScore = 72;
  String evalSummary = 'Initial evaluation summary.';

  @override
  bool get isConfigured => true;

  @override
  Stream<String> streamInitialQuestion({
    SessionController? sessionController,
    String? candidateName,
    int totalTarget = 8,
  }) async* {
    yield 'Welcome! Tell me about yourself.';
  }

  @override
  Stream<String> streamSessionReply({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    int totalTarget = 8,
  }) async* {
    yield 'Good point. ';
    yield 'What trade-offs did you consider?';
  }

  @override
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
    return SessionEvaluationResult(
      overallScore: evalScore,
      overallGrade: evalScore >= 80 ? 'Strong' : 'Good',
      summary: evalSummary,
      metrics: EvaluationConfig.metricsForModule(module)
          .map(
            (def) => FeedbackMetric(
              title: def.name,
              score: (def.maxMarks * (evalScore / 100.0)).round(),
              maxScore: def.maxMarks,
              icon: FeedbackMetric.iconForTitle(def.name),
              status: EvaluationConfig.statusForScore(
                (def.maxMarks * (evalScore / 100.0)).round(),
                def.maxMarks,
              ),
            ),
          )
          .toList(),
      keyStrengths: const ['Clear communication'],
      areasToImprove: const ['Add concrete metrics'],
      improvementTips: const ['Practice STAR stories'],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late AppDatabase appDatabase;
  late AppDatabaseService dbService;

  setUp(() async {
    Get.reset();
    Get.testMode = true;
    appDatabase = AppDatabase.instance;
    await appDatabase.close();
    await appDatabase.init(inMemory: true);

    dbService = AppDatabaseService();
    await dbService.purgeDummySessions();
    Get.put<AppDatabaseService>(dbService, permanent: true);
  });

  tearDown(() async {
    if (Get.isRegistered<TtsService>()) {
      await Get.find<TtsService>().stop();
    }
    if (Get.isRegistered<InterviewSessionController>()) {
      Get.find<InterviewSessionController>().onClose();
    }
    Get.reset();
    await appDatabase.close();
  });

  test(
    'Remaining Session continues with the same session ID and updates existing SQLite, Progress, and Home records without duplicates',
    () async {
      final ai = _ScriptedEvalAiService();
      final tts = TtsService()..initSync();
      final stt = WhisperSttService()..initSync();
      final homeCtrl = HomeController();
      final sessionCtrl = SessionController()
        ..selectModule(PracticeModule.mockInterview);
      sessionCtrl.targetJobRole.value = 'Software Engineer';
      final profileCtrl = ProfileController();
      final progressCtrl = ProgressController();

      Get.put<AiService>(ai, permanent: true);
      Get.put<TtsService>(tts, permanent: true);
      Get.put<WhisperSttService>(stt, permanent: true);
      Get.put<HomeController>(homeCtrl, permanent: true);
      Get.put<SessionController>(sessionCtrl, permanent: true);
      Get.put<ProfileController>(profileCtrl, permanent: true);
      Get.put<ProgressController>(progressCtrl, permanent: true);

      // Seed an unrelated prior session to verify it is never deleted or overwritten
      final unrelated = ChatSessionItem(
        id: 'chat_unrelated_1',
        title: 'Travel Practice',
        module: PracticeModule.englishConversation,
        updatedAt: DateTime.now().subtract(const Duration(days: 1)),
        startTime: DateTime.now().subtract(const Duration(days: 1, minutes: 5)),
        endTime: DateTime.now().subtract(const Duration(days: 1)),
        score: 65,
        messageCount: 4,
        summary: 'Unrelated session.',
      );
      await dbService.saveCompleteSession(session: unrelated);
      homeCtrl.addChatSession(unrelated, persistToDb: false);
      homeCtrl.activeChatId.value = null;

      // 1. Start new interview session, answer once, and end session
      final interviewCtrl = Get.put(InterviewSessionController());
      await tts.stop();
      final originalSessionId = interviewCtrl.activeSessionId;
      expect(originalSessionId, isNotEmpty);

      await interviewCtrl.submitUserMessage('I built a desktop app using Flutter and SQLite.');
      await tts.stop();
      interviewCtrl.elapsedDuration.value = const Duration(minutes: 4, seconds: 30);

      ai.evalScore = 74;
      ai.evalSummary = 'First end summary.';
      await interviewCtrl.endSession();

      expect(homeCtrl.recentChats.where((c) => c.id == originalSessionId).length, equals(1));
      expect(progressCtrl.filteredFeedbackSessions.length, equals(2));
      expect(progressCtrl.overviewStats.totalSessions, equals(2));
      final firstMsgCount = interviewCtrl.transcriptMessages.length;

      // 2. Click "Remaining Session" -> resumeAfterFeedback keeps same session ID & messages
      interviewCtrl.resumeAfterFeedback();
      expect(interviewCtrl.activeSessionId, equals(originalSessionId));
      expect(interviewCtrl.sessionEndTime.value, isNull);
      expect(interviewCtrl.transcriptMessages.length, equals(firstMsgCount));

      // 3. Continue interview with another answer and end session again
      await interviewCtrl.submitUserMessage('I added database indexes to speed up transcript queries.');
      await tts.stop();
      interviewCtrl.elapsedDuration.value = const Duration(minutes: 6, seconds: 29);

      ai.evalScore = 88;
      ai.evalSummary = 'Final updated summary.';
      await interviewCtrl.endSession();

      // Verify in-memory lists have ONLY 1 record for originalSessionId (2 total including unrelated)
      expect(homeCtrl.recentChats.length, equals(2));
      expect(homeCtrl.recentChats.where((c) => c.id == originalSessionId).length, equals(1));
      expect(progressCtrl.filteredFeedbackSessions.length, equals(2));
      expect(progressCtrl.overviewStats.totalSessions, equals(2));

      final updatedInHome = homeCtrl.recentChats.firstWhere((c) => c.id == originalSessionId);
      expect(updatedInHome.score, equals(88));
      expect(updatedInHome.summary, equals('Final updated summary.'));
      expect(updatedInHome.messageCount, equals(firstMsgCount + 2));

      // Verify SQLite has ONLY 1 row for originalSessionId and all messages preserved without duplicates
      final dbSessions = await dbService.getAllSessions();
      expect(dbSessions.length, equals(2));
      expect(dbSessions.where((s) => s.id == originalSessionId).length, equals(1));

      final dbSession = await dbService.getSessionById(originalSessionId);
      expect(dbSession, isNotNull);
      expect(dbSession!.score, equals(88));
      expect(dbSession.summary, equals('Final updated summary.'));
      expect(dbSession.messageCount, equals(firstMsgCount + 2));

      final dbMessages = await dbService.getTranscriptMessages(originalSessionId);
      expect(dbMessages.length, equals(firstMsgCount + 2));

      final dbMetrics = await dbService.getSessionMetrics(originalSessionId);
      expect(dbMetrics.length, equals(7));

      // 4. Simulate app restart / DB reload -> Progress stats & list remain deduplicated & updated
      await homeCtrl.reloadSessionsFromDatabase();
      await progressCtrl.reloadSessions();
      expect(homeCtrl.recentChats.length, equals(2));
      expect(progressCtrl.filteredFeedbackSessions.length, equals(2));
      expect(progressCtrl.overviewStats.totalSessions, equals(2));
      // Avg score of 88 and 65 = 76.5 -> rounds to 77
      expect(progressCtrl.overviewStats.avgScore, equals(77));
      // Unrelated session remained untouched
      expect(
        homeCtrl.recentChats.firstWhere((c) => c.id == 'chat_unrelated_1').score,
        equals(65),
      );
    },
  );

  test(
    'ReviewFeedbackController.viewSessionChat tracks activeSessionId across evaluations',
    () async {
      final session = ChatSessionItem(
        id: 'chat_review_1',
        title: 'Backend Mock',
        module: PracticeModule.mockInterview,
        updatedAt: DateTime.now(),
        startTime: DateTime.now().subtract(const Duration(minutes: 5)),
        endTime: DateTime.now(),
        score: 80,
        messageCount: 4,
      );
      final reviewCtrl = ReviewFeedbackController();
      Get.put(reviewCtrl);
      reviewCtrl.loadSessionFeedback(session);
      expect(reviewCtrl.activeSessionId, equals('chat_review_1'));
    },
  );
}
