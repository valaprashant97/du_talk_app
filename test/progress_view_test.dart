import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/modules/home/bindings/home_binding.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/progress/controllers/progress_controller.dart';
import 'package:du_talk_app/app/modules/progress/models/progress_models.dart';
import 'package:du_talk_app/app/modules/progress/views/progress_view.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';

void _seedProgressTestChats(HomeController homeController) {
  final now = DateTime.now();
  homeController.recentChats.assignAll([
    ChatSessionItem(
      id: 'chat_1',
      title: 'Flutter Developer Interview',
      module: PracticeModule.mockInterview,
      updatedAt: now.subtract(const Duration(minutes: 15)),
      startTime: now.subtract(const Duration(minutes: 32)),
      endTime: now.subtract(const Duration(minutes: 15)),
      score: 79,
      messageCount: 18,
    ),
    ChatSessionItem(
      id: 'chat_2',
      title: 'Daily Life Conversation',
      module: PracticeModule.englishConversation,
      updatedAt: now.subtract(const Duration(hours: 2)),
      startTime: now.subtract(const Duration(hours: 2, minutes: 20)),
      endTime: now.subtract(const Duration(hours: 2)),
      score: 86,
      messageCount: 20,
    ),
  ]);
}

void main() {
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('ProgressController Unit Tests', () {
    test('Calculates overview statistics accurately from session data', () {
      final homeController = Get.put(HomeController());
      _seedProgressTestChats(homeController);
      final progressController = Get.put(ProgressController());

      // Ensure HomeController has test sessions
      expect(homeController.recentChats.isNotEmpty, isTrue);
      expect(progressController.allSessions.length, homeController.recentChats.length);

      final stats = progressController.overviewStats;
      expect(stats.totalSessions, greaterThan(0));
      expect(stats.avgScore, greaterThan(0));
      expect(stats.avgMessages, greaterThan(0));
      expect(stats.scoreProgress, inInclusiveRange(0.0, 1.0));
      expect(stats.avgPracticeTime, isNotEmpty);
    });

    test('Filters feedback items by module correctly', () {
      final homeController = Get.put(HomeController());
      _seedProgressTestChats(homeController);
      final progressController = Get.put(ProgressController());

      // Default All filter
      progressController.setFilter(ProgressFeedbackFilter.all);
      expect(progressController.filteredFeedbackSessions.length,
          progressController.allFeedbackCount);

      // English Conversation filter
      progressController.setFilter(ProgressFeedbackFilter.englishConversation);
      for (final s in progressController.filteredFeedbackSessions) {
        expect(s.module, PracticeModule.englishConversation);
      }

      // Mock Interview filter
      progressController.setFilter(ProgressFeedbackFilter.mockInterview);
      for (final s in progressController.filteredFeedbackSessions) {
        expect(s.module, PracticeModule.mockInterview);
      }
    });

    test('Period selector updates reactive period state', () {
      final homeController = Get.put(HomeController());
      _seedProgressTestChats(homeController);
      final progressController = Get.put(ProgressController());

      progressController.setPeriod(TimePeriod.last7Days);
      expect(progressController.selectedPeriod.value, TimePeriod.last7Days);

      progressController.setPeriod(TimePeriod.allTime);
      expect(progressController.selectedPeriod.value, TimePeriod.allTime);
    });

    test('Handles empty session list gracefully', () {
      final homeController = Get.put(HomeController());
      homeController.recentChats.clear();

      final progressController = Get.put(ProgressController());
      final stats = progressController.overviewStats;

      expect(stats.totalSessions, 0);
      expect(stats.avgScore, 0);
      expect(stats.avgPracticeTime, '0m 0s');
      expect(progressController.filteredFeedbackSessions.isEmpty, isTrue);
    });
  });

  group('ProgressView Widget Tests', () {
    testWidgets('Renders header, 4 overview cards, and recent feedback section', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      HomeBinding().dependencies();
      _seedProgressTestChats(Get.find<HomeController>());

      await tester.pumpWidget(
        GetMaterialApp(
          initialBinding: HomeBinding(),
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const Scaffold(body: ProgressView()),
        ),
      );
      await tester.pumpAndSettle();

      // Header verification
      expect(find.text('Progress'), findsWidgets);
      expect(find.text('Track your practice activity and improve your communication skills.'), findsOneWidget);

      // Time period selector
      expect(find.text('Last 7 Days'), findsOneWidget);
      expect(find.text('Last 30 Days'), findsOneWidget);
      expect(find.text('All Time'), findsOneWidget);

      // 4 Overview cards
      expect(find.text('Avg Practice Time'), findsOneWidget);
      expect(find.text('Total Sessions'), findsOneWidget);
      expect(find.text('Avg Messages'), findsOneWidget);
      expect(find.text('Avg Overall Score'), findsOneWidget);

      expect(find.text('Avg Time Per Session'), findsOneWidget);
      expect(find.text('Sessions Completed'), findsOneWidget);
      expect(find.text('Avg Messages Per Session'), findsOneWidget);
      expect(find.text('Overall Performance'), findsOneWidget);

      // Recent feedback section & tabs
      expect(find.text('Recent Feedback'), findsOneWidget);
      expect(find.text('Review your latest English conversation and interview performance.'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('English Conversation'), findsWidgets);
      expect(find.text('Interviews'), findsOneWidget);

      // Feedback list items content
      expect(find.text('Flutter Developer Interview'), findsWidgets);
      expect(find.text('Daily Life Conversation'), findsWidgets);
      expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsWidgets);
    });

    testWidgets('Filter tabs interactively filter recent feedback cards', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      HomeBinding().dependencies();
      _seedProgressTestChats(Get.find<HomeController>());

      await tester.pumpWidget(
        GetMaterialApp(
          initialBinding: HomeBinding(),
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: ProgressView()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap English tab
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      expect(find.text('Daily Life Conversation'), findsOneWidget);

      // Tap Interviews tab
      await tester.tap(find.text('Interviews'));
      await tester.pumpAndSettle();

      expect(find.text('Flutter Developer Interview'), findsOneWidget);
    });

    testWidgets('Tapping on a recent feedback list item navigates to Review & Feedback screen', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      HomeBinding().dependencies();
      _seedProgressTestChats(Get.find<HomeController>());

      await tester.pumpWidget(
        GetMaterialApp(
          initialBinding: HomeBinding(),
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: ProgressView()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on the first feedback list item
      await tester.tap(find.text('Flutter Developer Interview').first);
      await tester.pumpAndSettle();

      // Verify navigation to Review & Feedback screen
      expect(find.text('Review & Feedback'), findsOneWidget);
      expect(find.text('Flutter Developer Interview'), findsOneWidget);
    });

    testWidgets('Empty state renders correctly when no sessions exist', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final homeController = Get.put(HomeController());
      homeController.recentChats.clear();
      Get.put(ProgressController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: ProgressView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No practice sessions yet'), findsOneWidget);
      expect(find.text('Complete your first English conversation or interview session to see your progress here.'), findsOneWidget);
      expect(find.text('Start Practice'), findsOneWidget);
    });

    testWidgets('Dark theme renders cleanly without errors or overflows', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(
          initialBinding: HomeBinding(),
          getPages: AppPages.routes,
          theme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: ProgressView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Progress'), findsWidgets);
      expect(find.text('Recent Feedback'), findsOneWidget);
    });
  });
}
