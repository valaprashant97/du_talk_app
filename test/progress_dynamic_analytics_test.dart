import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/progress/controllers/progress_controller.dart';
import 'package:du_talk_app/app/modules/progress/models/progress_models.dart';
import 'package:du_talk_app/app/modules/progress/views/progress_view.dart';

void main() {
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('Progress Dynamic Analytics Calculation Tests', () {
    test('Calculates exact mathematical averages from real completed sessions', () {
      final progressController = Get.put(ProgressController());
      final now = DateTime.now();

      final session1 = ChatSessionItem(
        id: 'sess_1',
        title: 'Senior Software Engineer Mock',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 1)),
        startTime: now.subtract(const Duration(days: 1, minutes: 20)),
        endTime: now.subtract(const Duration(days: 1)), // Duration: 20m = 1200s
        score: 80,
        messageCount: 16,
      );

      final session2 = ChatSessionItem(
        id: 'sess_2',
        title: 'English Business Meeting',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(days: 2)),
        startTime: now.subtract(const Duration(days: 2, minutes: 10)),
        endTime: now.subtract(const Duration(days: 2)), // Duration: 10m = 600s
        score: 90,
        messageCount: 24,
      );

      progressController.setSessionsForTesting([session1, session2]);

      final stats = progressController.overviewStats;

      // Total Completed Sessions = 2
      expect(stats.totalSessions, equals(2));

      // Avg Score = (80 + 90) / 2 = 85
      expect(stats.avgScore, equals(85));
      expect(stats.avgScoreFormatted, equals('85/100'));
      expect(stats.scoreProgress, equals(0.85));

      // Avg Messages = (16 + 24) / 2 = 20
      expect(stats.avgMessages, equals(20));

      // Avg Duration = (1200 + 600) / 2 = 900s = 15m
      expect(stats.avgPracticeTime, equals('15m'));
    });

    test('Strictly excludes incomplete, un-evaluated, zero-message, or invalid sessions', () {
      final progressController = Get.put(ProgressController());
      final now = DateTime.now();

      final validSession = ChatSessionItem(
        id: 'valid_1',
        title: 'Valid Completed Session',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 1)),
        startTime: now.subtract(const Duration(days: 1, minutes: 12)),
        endTime: now.subtract(const Duration(days: 1)),
        score: 84,
        messageCount: 14,
      );

      // Incomplete: score is null
      final incompleteNoScore = ChatSessionItem(
        id: 'inc_1',
        title: 'Abandoned Session',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 1)),
        score: null,
        messageCount: 5,
      );

      // Incomplete: zero score
      final incompleteZeroScore = ChatSessionItem(
        id: 'inc_2',
        title: 'Zero Score Session',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(days: 1)),
        score: 0,
        messageCount: 10,
      );

      // Incomplete: zero messages
      final incompleteZeroMessages = ChatSessionItem(
        id: 'inc_3',
        title: 'No Chat Messages',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(days: 1)),
        score: 85,
        messageCount: 0,
      );

      // Invalid: empty ID or title
      final invalidEmptyId = ChatSessionItem(
        id: '   ',
        title: 'Blank ID',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 1)),
        score: 90,
        messageCount: 15,
      );

      final invalidEmptyTitle = ChatSessionItem(
        id: 'valid_id_blank_title',
        title: '   ',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 1)),
        score: 90,
        messageCount: 15,
      );

      progressController.setSessionsForTesting([
        validSession,
        incompleteNoScore,
        incompleteZeroScore,
        incompleteZeroMessages,
        invalidEmptyId,
        invalidEmptyTitle,
      ]);

      // Only validSession must be included
      expect(progressController.allCompletedSessions.length, equals(1));
      expect(progressController.allCompletedSessions.first.id, equals('valid_1'));
      expect(progressController.overviewStats.totalSessions, equals(1));
      expect(progressController.overviewStats.avgScore, equals(84));
      expect(progressController.filteredFeedbackSessions.length, equals(1));
    });

    test('Date filters (Last 7 Days, Last 30 Days, All Time) partition accurately', () {
      final progressController = Get.put(ProgressController());
      final now = DateTime.now();

      // Session within last 7 days (3 days ago)
      final recentSession = ChatSessionItem(
        id: 'recent_1',
        title: 'Recent Session',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 3)),
        startTime: now.subtract(const Duration(days: 3, minutes: 10)),
        endTime: now.subtract(const Duration(days: 3)),
        score: 80,
        messageCount: 10,
      );

      // Session in window between 7 and 30 days ago (15 days ago)
      final midSession = ChatSessionItem(
        id: 'mid_1',
        title: 'Mid Session',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(days: 15)),
        startTime: now.subtract(const Duration(days: 15, minutes: 15)),
        endTime: now.subtract(const Duration(days: 15)),
        score: 90,
        messageCount: 20,
      );

      // Session older than 30 days (45 days ago)
      final oldSession = ChatSessionItem(
        id: 'old_1',
        title: 'Old Session',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 45)),
        startTime: now.subtract(const Duration(days: 45, minutes: 30)),
        endTime: now.subtract(const Duration(days: 45)),
        score: 70,
        messageCount: 30,
      );

      progressController.setSessionsForTesting([
        recentSession,
        midSession,
        oldSession,
      ]);

      // 1. Last 7 Days: only recentSession
      progressController.setPeriod(TimePeriod.last7Days);
      expect(progressController.periodSessions.length, equals(1));
      expect(progressController.overviewStats.totalSessions, equals(1));
      expect(progressController.overviewStats.avgScore, equals(80));

      // 2. Last 30 Days: recentSession + midSession
      progressController.setPeriod(TimePeriod.last30Days);
      expect(progressController.periodSessions.length, equals(2));
      expect(progressController.overviewStats.totalSessions, equals(2));
      expect(progressController.overviewStats.avgScore, equals(85)); // (80 + 90) / 2

      // 3. All Time: all 3 sessions
      progressController.setPeriod(TimePeriod.allTime);
      expect(progressController.periodSessions.length, equals(3));
      expect(progressController.overviewStats.totalSessions, equals(3));
      expect(progressController.overviewStats.avgScore, equals(80)); // (80 + 90 + 70) / 3
      expect(progressController.overviewStats.totalSessionsTrend, equals('+0%')); // All-time trend is neutral
    });

    test('Category filters (All, Interviews, English) filter and count correctly', () {
      final progressController = Get.put(ProgressController());
      final now = DateTime.now();

      final interview1 = ChatSessionItem(
        id: 'int_1',
        title: 'System Design Interview',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 1)),
        score: 82,
        messageCount: 15,
      );

      final interview2 = ChatSessionItem(
        id: 'int_2',
        title: 'HR Behavioral Interview',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 2)),
        score: 78,
        messageCount: 12,
      );

      final english1 = ChatSessionItem(
        id: 'eng_1',
        title: 'Casual Chit-Chat',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(days: 3)),
        score: 92,
        messageCount: 20,
      );

      progressController.setSessionsForTesting([interview1, interview2, english1]);

      expect(progressController.allFeedbackCount, equals(3));
      expect(progressController.mockInterviewCount, equals(2));
      expect(progressController.englishConversationCount, equals(1));

      // Filter: All
      progressController.setFilter(ProgressFeedbackFilter.all);
      expect(progressController.filteredFeedbackSessions.length, equals(3));

      // Filter: Mock Interview
      progressController.setFilter(ProgressFeedbackFilter.mockInterview);
      expect(progressController.filteredFeedbackSessions.length, equals(2));
      for (final s in progressController.filteredFeedbackSessions) {
        expect(s.module, equals(PracticeModule.mockInterview));
      }

      // Filter: English Conversation
      progressController.setFilter(ProgressFeedbackFilter.englishConversation);
      expect(progressController.filteredFeedbackSessions.length, equals(1));
      expect(progressController.filteredFeedbackSessions.first.module,
          equals(PracticeModule.englishConversation));
    });

    test('Recent Feedback list sorts chronologically from newest to oldest', () {
      final progressController = Get.put(ProgressController());
      final now = DateTime.now();

      final oldest = ChatSessionItem(
        id: 'old',
        title: 'Oldest Session',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 5)),
        score: 75,
        messageCount: 10,
      );

      final newest = ChatSessionItem(
        id: 'new',
        title: 'Newest Session',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(minutes: 10)),
        score: 88,
        messageCount: 14,
      );

      final middle = ChatSessionItem(
        id: 'mid',
        title: 'Middle Session',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 1)),
        score: 82,
        messageCount: 12,
      );

      progressController.setSessionsForTesting([oldest, newest, middle]);

      final sorted = progressController.filteredFeedbackSessions;
      expect(sorted[0].id, equals('new'));
      expect(sorted[1].id, equals('mid'));
      expect(sorted[2].id, equals('old'));
    });

    test('Reactive callbacks onSessionCompleted and onSessionDeleted update state live', () {
      final progressController = Get.put(ProgressController());
      final now = DateTime.now();

      expect(progressController.overviewStats.totalSessions, equals(0));

      final newSession = ChatSessionItem(
        id: 'live_1',
        title: 'Live Practice Session',
        module: PracticeModule.mockInterview,
        updatedAt: now,
        startTime: now.subtract(const Duration(minutes: 10)),
        endTime: now,
        score: 88,
        messageCount: 15,
      );

      // Session completed callback
      progressController.onSessionCompleted(newSession);
      expect(progressController.overviewStats.totalSessions, equals(1));
      expect(progressController.overviewStats.avgScore, equals(88));
      expect(progressController.filteredFeedbackSessions.length, equals(1));

      // Session deleted callback
      progressController.onSessionDeleted('live_1');
      expect(progressController.overviewStats.totalSessions, equals(0));
      expect(progressController.overviewStats.avgScore, equals(0));
      expect(progressController.filteredFeedbackSessions.isEmpty, isTrue);
    });

    test('Empty state produces clean zeroed metrics without fabricated data', () {
      final progressController = Get.put(ProgressController());
      progressController.setSessionsForTesting([]);

      final stats = progressController.overviewStats;
      expect(stats.totalSessions, equals(0));
      expect(stats.avgScore, equals(0));
      expect(stats.avgScoreFormatted, equals('0/100'));
      expect(stats.scoreProgress, equals(0.0));
      expect(stats.avgPracticeTime, equals('0m 0s'));
      expect(stats.avgMessages, equals(0));
      expect(stats.totalSessionsTrend, equals('+0%'));
      expect(stats.avgScoreTrend, equals('+0%'));
      expect(stats.avgPracticeTimeTrend, equals('+0%'));
      expect(stats.avgMessagesTrend, equals('+0%'));
    });
  });

  group('ProgressView Dynamic UI Rendering Tests', () {
    testWidgets('Renders real session data dynamically across all sections', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final now = DateTime.now();
      final testSessions = [
        ChatSessionItem(
          id: 'test_int_1',
          title: 'Senior Flutter Specialist Interview',
          module: PracticeModule.mockInterview,
          updatedAt: now.subtract(const Duration(hours: 1)),
          startTime: now.subtract(const Duration(hours: 1, minutes: 25)),
          endTime: now.subtract(const Duration(hours: 1)),
          score: 92,
          messageCount: 22,
        ),
        ChatSessionItem(
          id: 'test_eng_1',
          title: 'Everyday English Fluency',
          module: PracticeModule.englishConversation,
          updatedAt: now.subtract(const Duration(hours: 3)),
          startTime: now.subtract(const Duration(hours: 3, minutes: 15)),
          endTime: now.subtract(const Duration(hours: 3)),
          score: 86,
          messageCount: 18,
        ),
      ];

      final homeController = Get.put(HomeController());
      homeController.recentChats.assignAll(testSessions);

      final progressController = Get.put(ProgressController());
      progressController.setSessionsForTesting(testSessions);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: ProgressView()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify overview cards render dynamically calculated stats
      // Total Sessions = 2
      expect(find.text('2'), findsWidgets);
      // Avg Score = (92 + 86) / 2 = 89 -> '89/100'
      expect(find.text('89/100'), findsOneWidget);
      // Avg Messages = (22 + 18) / 2 = 20
      expect(find.text('20'), findsOneWidget);
      // Avg Practice Time = (25m + 15m) / 2 = 20m
      expect(find.text('20m'), findsOneWidget);

      // Verify Recent Feedback section renders session titles
      expect(find.text('Senior Flutter Specialist Interview'), findsOneWidget);
      expect(find.text('Everyday English Fluency'), findsOneWidget);

      // Verify scores on cards
      expect(find.text('92/100'), findsOneWidget);
      expect(find.text('86/100'), findsOneWidget);
    });

    testWidgets('Empty state renders correctly with Start Practice action when 0 sessions exist', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final homeController = Get.put(HomeController());
      homeController.recentChats.clear();

      final progressController = Get.put(ProgressController());
      progressController.setSessionsForTesting([]);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: ProgressView()),
        ),
      );
      await tester.pumpAndSettle();

      // Zero stats in overview cards
      expect(find.text('0'), findsWidgets);
      expect(find.text('0/100'), findsOneWidget);
      expect(find.text('0m 0s'), findsOneWidget);

      // Empty state
      expect(find.text('No practice sessions yet'), findsOneWidget);
      expect(find.text('Start Practice'), findsOneWidget);
    });

    test('Zero previous-period baseline returns +0% (never fake +100%) and accurate period-over-period percentages', () {
      final progressController = Get.put(ProgressController());
      final now = DateTime.now();

      // Only current-week sessions -> no previous baseline -> all trends +0%
      final current1 = ChatSessionItem(
        id: 'cur_1',
        title: 'Mock 1',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 1)),
        startTime: now.subtract(const Duration(days: 1, minutes: 10)),
        endTime: now.subtract(const Duration(days: 1)),
        score: 80,
        messageCount: 10,
      );
      progressController.setPeriod(TimePeriod.last7Days);
      progressController.setSessionsForTesting([current1]);

      final noBaseline = progressController.overviewStats;
      expect(noBaseline.totalSessionsTrend, equals('+0%'));
      expect(noBaseline.avgScoreTrend, equals('+0%'));
      expect(noBaseline.avgPracticeTimeTrend, equals('+0%'));
      expect(noBaseline.avgMessagesTrend, equals('+0%'));

      // Add prior-week session (10 days ago): score 100, 20m (1200s), 20 msgs
      // vs current week (2 sessions: score 80, 10m=600s, 10 msgs; and score 80, 10m=600s, 10 msgs)
      final prev1 = ChatSessionItem(
        id: 'prev_1',
        title: 'Prev Mock',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 10)),
        startTime: now.subtract(const Duration(days: 10, minutes: 20)),
        endTime: now.subtract(const Duration(days: 10)),
        score: 100,
        messageCount: 20,
      );
      final current2 = ChatSessionItem(
        id: 'cur_2',
        title: 'Mock 2',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 2)),
        startTime: now.subtract(const Duration(days: 2, minutes: 10)),
        endTime: now.subtract(const Duration(days: 2)),
        score: 80,
        messageCount: 10,
      );
      progressController.setSessionsForTesting([current1, current2, prev1]);

      final withBaseline = progressController.overviewStats;
      expect(withBaseline.totalSessions, equals(2));
      expect(withBaseline.totalSessionsTrend, equals('+100%')); // 2 vs 1
      expect(withBaseline.avgScoreTrend, equals('-20%')); // 80 vs 100
      expect(withBaseline.avgPracticeTimeTrend, equals('-50%')); // 600s vs 1200s
      expect(withBaseline.avgMessagesTrend, equals('-50%')); // 10 vs 20
    });

    test('Period and module filters apply consistently to both overviewStats and filteredFeedbackSessions', () {
      final progressController = Get.put(ProgressController());
      final now = DateTime.now();

      final recentInterview = ChatSessionItem(
        id: 'r_int',
        title: 'Recent Interview',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 2)),
        startTime: now.subtract(const Duration(days: 2, minutes: 10)),
        endTime: now.subtract(const Duration(days: 2)),
        score: 70,
        messageCount: 6,
      );
      final recentEnglish = ChatSessionItem(
        id: 'r_eng',
        title: 'Recent English',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(days: 3)),
        startTime: now.subtract(const Duration(days: 3, minutes: 20)),
        endTime: now.subtract(const Duration(days: 3)),
        score: 90,
        messageCount: 14,
      );
      final oldInterview = ChatSessionItem(
        id: 'o_int',
        title: 'Old Interview',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(days: 45)),
        startTime: now.subtract(const Duration(days: 45, minutes: 30)),
        endTime: now.subtract(const Duration(days: 45)),
        score: 50,
        messageCount: 4,
      );

      progressController.setSessionsForTesting([
        recentInterview,
        recentEnglish,
        oldInterview,
      ]);

      // Last 7 Days + All
      progressController.setPeriod(TimePeriod.last7Days);
      progressController.setFilter(ProgressFeedbackFilter.all);
      expect(progressController.filteredFeedbackSessions.length, equals(2));
      expect(progressController.overviewStats.totalSessions, equals(2));
      expect(progressController.overviewStats.avgScore, equals(80));

      // Last 7 Days + Interviews -> both stats and list reflect only recentInterview
      progressController.setFilter(ProgressFeedbackFilter.mockInterview);
      expect(progressController.filteredFeedbackSessions.length, equals(1));
      expect(progressController.overviewStats.totalSessions, equals(1));
      expect(progressController.overviewStats.avgScore, equals(70));

      // Last 7 Days + English -> both stats and list reflect only recentEnglish
      progressController.setFilter(ProgressFeedbackFilter.englishConversation);
      expect(progressController.filteredFeedbackSessions.length, equals(1));
      expect(progressController.overviewStats.totalSessions, equals(1));
      expect(progressController.overviewStats.avgScore, equals(90));

      // All Time + Interviews -> includes recentInterview + oldInterview
      progressController.setPeriod(TimePeriod.allTime);
      progressController.setFilter(ProgressFeedbackFilter.mockInterview);
      expect(progressController.filteredFeedbackSessions.length, equals(2));
      expect(progressController.overviewStats.totalSessions, equals(2));
      expect(progressController.overviewStats.avgScore, equals(60)); // (70+50)/2
    });

    test('Deleting the last session in HomeController updates ProgressController to empty', () async {
      final homeController = Get.put(HomeController());
      final now = DateTime.now();
      final onlySession = ChatSessionItem(
        id: 'only_1',
        title: 'Only Session',
        module: PracticeModule.mockInterview,
        updatedAt: now,
        startTime: now.subtract(const Duration(minutes: 5)),
        endTime: now,
        score: 85,
        messageCount: 8,
      );
      homeController.recentChats.assignAll([onlySession]);

      final progressController = Get.put(ProgressController());
      expect(progressController.overviewStats.totalSessions, equals(1));

      homeController.recentChats.clear();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(progressController.overviewStats.totalSessions, equals(0));
      expect(progressController.filteredFeedbackSessions, isEmpty);
    });
  });
}
