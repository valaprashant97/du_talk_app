import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/modules/home/bindings/home_binding.dart';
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
}
