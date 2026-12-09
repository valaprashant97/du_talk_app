import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/modules/home/bindings/home_binding.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/review_feedback/bindings/review_feedback_binding.dart';
import 'package:du_talk_app/app/modules/review_feedback/controllers/review_feedback_controller.dart';
import 'package:du_talk_app/app/modules/review_feedback/views/review_feedback_view.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';

void main() {
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('ReviewFeedbackView renders correctly for Mock Interview mode', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    // Setup session controller with mock interview
    final sessionCtrl = Get.put(SessionController());
    sessionCtrl.selectModule(PracticeModule.mockInterview);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const ReviewFeedbackView(),
        initialRoute: '/review-feedback',
      ),
    );
    ReviewFeedbackBinding().dependencies();
    await tester.pumpAndSettle();

    // Verify Title & Module badge & Duration icon
    expect(find.text('Review & Feedback'), findsOneWidget);
    expect(find.text('Mock Interview'), findsWidgets);
    expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
    expect(find.text('OVERALL'), findsOneWidget);

    // Verify Start and End time are removed
    expect(find.text('SESSION START'), findsNothing);
    expect(find.text('SESSION END'), findsNothing);

    // Verify Interview mode specific 10 metrics
    expect(find.text('Confidence'), findsOneWidget);
    expect(find.text('Communication Skills'), findsOneWidget);
    expect(find.text('Answer Quality'), findsOneWidget);
    expect(find.text('Technical Knowledge'), findsOneWidget);
    expect(find.text('Problem-Solving Skills'), findsOneWidget);
    expect(find.text('Answer Structure'), findsOneWidget);
    expect(find.text('English Fluency'), findsOneWidget);
    expect(find.text('Professionalism'), findsOneWidget);
    expect(find.text('Interview Readiness'), findsOneWidget);
    expect(find.text('Response Relevance'), findsOneWidget);

    // Verify Insights
    expect(find.text('Key Strengths'), findsOneWidget);
    expect(find.text('Areas to Improve'), findsOneWidget);
    expect(find.text('Improvement Tips'), findsOneWidget);

    // Verify Navigation Actions
    expect(find.text('Back to Home'), findsWidgets);
    expect(find.text('Remaining Session'), findsWidgets);
  });

  testWidgets('ReviewFeedbackView renders correctly for English Conversation mode', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    // Setup session controller with english conversation
    final sessionCtrl = Get.put(SessionController());
    sessionCtrl.selectModule(PracticeModule.englishConversation);
    sessionCtrl.setTopic('Daily Life');

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const ReviewFeedbackView(),
        initialRoute: '/review-feedback',
      ),
    );
    ReviewFeedbackBinding().dependencies();
    final reviewCtrl = Get.find<ReviewFeedbackController>();
    reviewCtrl.loadFeedbackData();
    await tester.pumpAndSettle();

    // Verify Title & Module badge & Duration icon
    expect(find.text('Review & Feedback'), findsOneWidget);
    expect(find.text('English Conversation'), findsWidgets);
    expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
    expect(find.text('OVERALL'), findsOneWidget);

    // Verify Start and End time are removed
    expect(find.text('SESSION START'), findsNothing);
    expect(find.text('SESSION END'), findsNothing);

    // Verify English Conversation mode specific 10 metrics
    expect(find.text('English Fluency'), findsOneWidget);
    expect(find.text('Grammar'), findsOneWidget);
    expect(find.text('Vocabulary'), findsOneWidget);
    expect(find.text('Pronunciation'), findsOneWidget);
    expect(find.text('Confidence'), findsOneWidget);
    expect(find.text('Sentence Formation'), findsOneWidget);
    expect(find.text('Speaking Clarity'), findsOneWidget);
    expect(find.text('Comprehension'), findsOneWidget);
    expect(find.text('Conversation Skills'), findsOneWidget);
    expect(find.text('Filler Word Control'), findsOneWidget);

    // Verify Insights
    expect(find.text('Key Strengths'), findsOneWidget);
    expect(find.text('Areas to Improve'), findsOneWidget);
    expect(find.text('Improvement Tips'), findsOneWidget);

    // Verify Navigation Actions
    expect(find.text('Back to Home'), findsWidgets);
    expect(find.text('Remaining Session'), findsWidgets);
  });

  testWidgets('Dynamically generates analytics from completed session conversation history', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    HomeBinding().dependencies();
    final homeCtrl = Get.find<HomeController>();
    final now = DateTime.now();
    homeCtrl.recentChats.assignAll([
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
    ]);
    final session = homeCtrl.recentChats.firstWhere((c) => c.id == 'chat_1');

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const ReviewFeedbackView(),
        initialRoute: '/review-feedback',
      ),
    );
    ReviewFeedbackBinding().dependencies();
    final reviewCtrl = Get.find<ReviewFeedbackController>();
    reviewCtrl.loadSessionFeedback(session);
    await tester.pumpAndSettle();

    // Verify dynamic scores and grades are populated from real conversation data
    expect(reviewCtrl.overallScore.value, greaterThan(60));
    expect(reviewCtrl.overallGrade.value, isNotEmpty);
    expect(reviewCtrl.performanceSummary.value, isNotEmpty);
    expect(reviewCtrl.metrics.length, equals(10));

    // Verify dynamic metrics reflect the conversation
    final techMetric = reviewCtrl.metrics.firstWhere((m) => m.title == 'Technical Knowledge');
    expect(techMetric.score, greaterThanOrEqualTo(75));

    // Verify key strengths, areas to improve, and tips are dynamically generated
    expect(reviewCtrl.keyStrengths.isNotEmpty, isTrue);
    expect(reviewCtrl.areasToImprove.isNotEmpty, isTrue);
    expect(reviewCtrl.improvementTips.isNotEmpty, isTrue);

    // Verify UI displays the dynamic score and topic
    expect(find.text('${reviewCtrl.overallScore.value}'), findsOneWidget);
    expect(find.text('Flutter Developer Interview'), findsWidgets);
  });

  testWidgets('Dynamically generates analytics for completed English conversation session', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    HomeBinding().dependencies();
    final homeCtrl = Get.find<HomeController>();
    final now = DateTime.now();
    homeCtrl.recentChats.assignAll([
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
    final session = homeCtrl.recentChats.firstWhere((c) => c.id == 'chat_2');

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const ReviewFeedbackView(),
        initialRoute: '/review-feedback',
      ),
    );
    ReviewFeedbackBinding().dependencies();
    final reviewCtrl = Get.find<ReviewFeedbackController>();
    reviewCtrl.loadSessionFeedback(session);
    await tester.pumpAndSettle();

    // Verify English conversation metrics are generated from conversation
    expect(reviewCtrl.currentModule.value, equals(PracticeModule.englishConversation));
    expect(reviewCtrl.metrics.length, equals(10));
    expect(reviewCtrl.metrics.any((m) => m.title == 'English Fluency'), isTrue);
    expect(reviewCtrl.metrics.any((m) => m.title == 'Filler Word Control'), isTrue);

    // Verify insights are generated
    expect(reviewCtrl.keyStrengths.isNotEmpty, isTrue);
    expect(reviewCtrl.areasToImprove.isNotEmpty, isTrue);
    expect(reviewCtrl.improvementTips.isNotEmpty, isTrue);

    expect(find.text('Daily Life Conversation'), findsWidgets);
  });

  testWidgets('Remaining Session button is disabled when opened from historical feedback (Progress), and enabled only after ending an active session', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final historicalSession = ChatSessionItem(
      id: 'chat_hist_1',
      title: 'Backend Mock',
      module: PracticeModule.mockInterview,
      updatedAt: DateTime.now().subtract(const Duration(hours: 1)),
      startTime: DateTime.now().subtract(const Duration(hours: 1, minutes: 8)),
      endTime: DateTime.now().subtract(const Duration(hours: 1)),
      score: 82,
      messageCount: 10,
    );

    // 1. Opened from Progress (canContinueSession: false) -> disabled
    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const ReviewFeedbackView(),
        initialRoute: '/review-feedback',
      ),
    );
    ReviewFeedbackBinding().dependencies();
    final reviewCtrl = Get.find<ReviewFeedbackController>();
    reviewCtrl.loadSessionFeedback(historicalSession);
    await tester.pumpAndSettle();

    expect(reviewCtrl.canContinueSession.value, isFalse);
    final disabledBtn = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Remaining Session').first,
    );
    expect(disabledBtn.onPressed, isNull);

    // Calling viewSessionChat() programmatically is a no-op when disabled
    reviewCtrl.viewSessionChat();
    await tester.pump();
    expect(Get.currentRoute, equals('/review-feedback'));

    // 2. Opened immediately after ending active session (canContinueSession: true) -> enabled
    reviewCtrl.canContinueSession.value = true;
    await tester.pumpAndSettle();

    final enabledBtn = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Remaining Session').first,
    );
    expect(enabledBtn.onPressed, isNotNull);
  });
}
