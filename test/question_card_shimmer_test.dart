import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/views/interview_session_view.dart';
import 'package:du_talk_app/app/modules/interview_session/widgets/interview_main_panel.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';

void main() {
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('InterviewMainPanel Shimmer and Error Widget Tests', () {
    testWidgets(
      'Shows shimmer loading placeholder when isLoadingQuestion is true and no static text',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const Scaffold(
              body: InterviewMainPanel(
                questionText: '',
                isLoadingQuestion: true,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Shimmer placeholder should be rendered
        expect(
          find.byKey(const ValueKey('question_shimmer_placeholder')),
          findsOneWidget,
        );

        // Static fallback text should NOT be present
        expect(find.textContaining('StatelessWidget'), findsNothing);
      },
    );

    testWidgets(
      'Replaces shimmer with actual question text when question is received',
      (WidgetTester tester) async {
        const sampleQuestion =
            'What are the key architectural differences between Riverpod and Bloc?';

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const Scaffold(
              body: InterviewMainPanel(
                questionText: sampleQuestion,
                isLoadingQuestion: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          find.byKey(const ValueKey('question_shimmer_placeholder')),
          findsNothing,
        );
        expect(find.text(sampleQuestion), findsOneWidget);
      },
    );

    testWidgets(
      'Shows error message with retry button when questionErrorMessage is set and invokes callback',
      (WidgetTester tester) async {
        bool retryCalled = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: Scaffold(
              body: InterviewMainPanel(
                questionText: '',
                isLoadingQuestion: false,
                questionErrorMessage: 'Failed to generate initial question.',
                onRetryQuestion: () {
                  retryCalled = true;
                },
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('Failed to generate initial question.'),
          findsOneWidget,
        );
        expect(find.text('Retry Question'), findsOneWidget);

        await tester.tap(find.text('Retry Question'));
        await tester.pump();

        expect(retryCalled, isTrue);
      },
    );
  });

  group('InterviewSessionView Shimmer Integration Tests', () {
    testWidgets(
      'Session screen displays shimmer while AI generates first question and transitions cleanly to received text',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final homeController = HomeController();
        Get.put<HomeController>(homeController);

        final sessionController = SessionController();
        Get.put<SessionController>(sessionController);

        final interviewController = InterviewSessionController();
        Get.put<InterviewSessionController>(interviewController);
        addTearDown(() {
          interviewController.onClose();
        });

        // Simulate new session starting with AI generating
        interviewController.questionErrorMessage.value = '';
        interviewController.currentQuestionText.value = '';
        interviewController.transcriptMessages.clear();
        interviewController.isAiGenerating.value = true;

        await tester.pumpWidget(
          GetMaterialApp(
            getPages: AppPages.routes,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const InterviewSessionView(),
          ),
        );
        await tester.pump();
        interviewController.questionErrorMessage.value = '';
        interviewController.isAiGenerating.value = true;
        await tester.pump(const Duration(milliseconds: 300));

        // Shimmer placeholder must be visible
        expect(
          find.byKey(const ValueKey('question_shimmer_placeholder')),
          findsOneWidget,
        );
        // Static question text must not be shown
        expect(find.textContaining('StatelessWidget'), findsNothing);

        // Now AI delivers the generated question
        const generatedQuestion =
            'Good morning! Could you walk me through how you implement clean architecture in Flutter?';
        interviewController.currentQuestionText.value = generatedQuestion;
        interviewController.isAiGenerating.value = false;

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Shimmer placeholder is gone and question text is visible
        expect(
          find.byKey(const ValueKey('question_shimmer_placeholder')),
          findsNothing,
        );
        expect(find.text(generatedQuestion), findsOneWidget);

        // Now simulate API failure on subsequent request
        interviewController.questionErrorMessage.value =
            'Connection timed out. Please retry.';
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          find.text('Connection timed out. Please retry.'),
          findsOneWidget,
        );
        expect(find.text('Retry Question'), findsOneWidget);

        interviewController.pauseSession();
      },
    );
  });
}
