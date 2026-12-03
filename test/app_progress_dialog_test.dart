import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/core/widgets/app_progress_dialog.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/views/interview_session_view.dart';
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

  group('AppProgressDialogController Unit Tests', () {
    test('Initializes with default and custom values', () {
      final controller = AppProgressDialogController(
        title: 'Analyzing your session...',
        message: 'Reviewing transcript...',
        progress: 0.25,
        stages: const ['Analysis', 'Feedback', 'Save'],
      );

      expect(controller.title, equals('Analyzing your session...'));
      expect(controller.message, equals('Reviewing transcript...'));
      expect(controller.progress, equals(0.25));
      expect(controller.currentStageIndex, equals(0));
      expect(controller.stages.length, equals(3));
      expect(controller.isCompleted, isFalse);
      expect(controller.isError, isFalse);
    });

    test('updateStage updates title, message, progress and stage index', () {
      final controller = AppProgressDialogController();
      bool notified = false;
      controller.addListener(() => notified = true);

      controller.updateStage(
        title: 'Generating AI Feedback...',
        message: 'Evaluating answer quality...',
        progress: 0.65,
        stageIndex: 1,
      );

      expect(notified, isTrue);
      expect(controller.title, equals('Generating AI Feedback...'));
      expect(controller.message, equals('Evaluating answer quality...'));
      expect(controller.progress, equals(0.65));
      expect(controller.currentStageIndex, equals(1));
    });

    test('Clamps progress between 0.0 and 1.0', () {
      final controller = AppProgressDialogController();

      controller.updateProgress(1.5);
      expect(controller.progress, equals(1.0));

      controller.updateProgress(-0.5);
      expect(controller.progress, equals(0.0));
    });

    test('complete marks dialog as completed with 100% progress', () {
      final controller = AppProgressDialogController(title: 'Processing...');
      controller.complete(
        title: 'Feedback Ready!',
        message: 'Opening review...',
      );

      expect(controller.isCompleted, isTrue);
      expect(controller.progress, equals(1.0));
      expect(controller.title, equals('Feedback Ready!'));
      expect(controller.message, equals('Opening review...'));
    });

    test('error marks dialog as error state', () {
      final controller = AppProgressDialogController();
      controller.error(title: 'Generation Failed', message: 'Network timeout');

      expect(controller.isError, isTrue);
      expect(controller.isCompleted, isFalse);
      expect(controller.title, equals('Generation Failed'));
      expect(controller.errorMessage, equals('Network timeout'));
    });
  });

  group('AppProgressDialog Widget Tests', () {
    testWidgets('Renders title, message, animated indicator and progress bar', (
      tester,
    ) async {
      final controller = AppProgressDialogController(
        title: 'Analyzing your session...',
        message: 'Extracting conversation transcript...',
        progress: 0.35,
        stages: const ['Analysis', 'Feedback', 'Save'],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: AppProgressDialog(controller: controller)),
        ),
      );

      expect(find.text('Analyzing your session...'), findsOneWidget);
      expect(
        find.text('Extracting conversation transcript...'),
        findsOneWidget,
      );
      expect(find.text('35%'), findsOneWidget);
      expect(find.text('Stage 1 of 3'), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);

      // Verify redundant stages box is removed from dialog
      expect(find.text('In progress'), findsNothing);
    });

    testWidgets('Updates dynamically when controller properties change', (
      tester,
    ) async {
      final controller = AppProgressDialogController(
        title: 'Analyzing your session...',
        message: 'Step 1 description',
        progress: 0.20,
        stages: const ['Analysis', 'Feedback', 'Save'],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: AppProgressDialog(controller: controller)),
        ),
      );

      expect(find.text('Analyzing your session...'), findsOneWidget);
      expect(find.text('20%'), findsOneWidget);

      // Update to Stage 2
      controller.updateStage(
        title: 'Generating AI Feedback...',
        message: 'Evaluating responses...',
        progress: 0.65,
        stageIndex: 1,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Generating AI Feedback...'), findsOneWidget);
      expect(find.text('Evaluating responses...'), findsOneWidget);
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('Stage 2 of 3'), findsOneWidget);

      // Update to complete
      controller.complete(
        title: 'Feedback Ready!',
        message: 'Completed successfully.',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Feedback Ready!'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('Renders error state with error icon and message', (
      tester,
    ) async {
      final controller = AppProgressDialogController(title: 'Analyzing...');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(body: AppProgressDialog(controller: controller)),
        ),
      );

      controller.error(
        title: 'Evaluation Error',
        message: 'AI Service unreachable',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Evaluation Error'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    });
  });

  group('Session to Feedback Progress Dialog Integration Tests', () {
    testWidgets(
      'Ending session triggers animated progress dialog, saves data, and navigates to ReviewFeedbackView',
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

        await tester.pumpWidget(
          GetMaterialApp(
            getPages: AppPages.routes,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const InterviewSessionView(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Click the End button to open confirmation dialog
        await tester.tap(find.text('End'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('End Session?'), findsOneWidget);

        final previousRecentCount = homeController.recentChats.length;

        // Tap 'End Session' button in confirmation dialog
        await tester.tap(find.widgetWithText(ElevatedButton, 'End Session'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Confirmation dialog should be dismissed
        expect(find.text('End Session?'), findsNothing);

        // Verify that database/session saving was completed and HomeController was updated
        expect(
          homeController.recentChats.length,
          equals(previousRecentCount + 1),
        );

        // Verify navigation to ReviewFeedbackView occurred only after completion
        expect(find.byType(ReviewFeedbackView), findsOneWidget);
      },
    );

    testWidgets(
      'Question card reactively updates when currentQuestionText changes',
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

        await tester.pumpWidget(
          GetMaterialApp(
            getPages: AppPages.routes,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const InterviewSessionView(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        const updatedQuestion =
            'Can you explain how Dart handles asynchronous programming using the Event Loop, Isolates, and Streams?';
        interviewController.questionErrorMessage.value = '';
        interviewController.currentQuestionText.value = updatedQuestion;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text(updatedQuestion), findsOneWidget);

        interviewController.pauseSession();
      },
    );
  });
}
