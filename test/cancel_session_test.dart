import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/constants/app_constants.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/views/interview_session_view.dart';
import 'package:du_talk_app/app/modules/interview_session/widgets/interview_transcript_panel.dart';
import 'package:du_talk_app/app/modules/review_feedback/views/review_feedback_view.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';

void main() {
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('Cancel Session Feature Tests', () {
    test('cancelSession stops session without adding a saved chat in HomeController', () {
      final homeController = HomeController();
      Get.put<HomeController>(homeController);

      final sessionController = SessionController();
      Get.put<SessionController>(sessionController);

      final interviewController = InterviewSessionController();
      Get.put<InterviewSessionController>(interviewController);

      final initialChatsCount = homeController.recentChats.length;

      // Call cancelSession
      interviewController.cancelSession();

      // Recent chats should NOT have increased
      expect(homeController.recentChats.length, equals(initialChatsCount));
      expect(interviewController.isListening.value, isFalse);
      expect(interviewController.isTranscribing.value, isFalse);
    });

    testWidgets('InterviewTranscriptPanel dialog displays Cancel Session button and triggers callback',
        (WidgetTester tester) async {
      bool endSessionCalled = false;
      bool cancelSessionCalled = false;

      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: InterviewTranscriptPanel(
              messages: const [],
              timerText: '01:23',
              onEndSession: () => endSessionCalled = true,
              onCancelSession: () => cancelSessionCalled = true,
            ),
          ),
        ),
      );

      // Verify the 'End' button exists
      final endButton = find.text('End');
      expect(endButton, findsOneWidget);

      // Tap 'End' to open the dialog
      await tester.tap(endButton);
      await tester.pumpAndSettle();

      // Verify dialog is shown with title and 3 buttons
      expect(find.text('End Session?'), findsOneWidget);
      expect(find.text('Continue Practice'), findsOneWidget);
      expect(find.text('Cancel Session'), findsOneWidget);
      expect(find.text('End Session'), findsOneWidget);

      // Tap 'Cancel Session'
      await tester.tap(find.text('Cancel Session'));
      await tester.pumpAndSettle();

      // Dialog should be dismissed and callback fired
      expect(cancelSessionCalled, isTrue);
      expect(endSessionCalled, isFalse);
      expect(find.text('End Session?'), findsNothing);
    });

    testWidgets('Continue Practice button dismisses dialog without triggering cancel or end callbacks',
        (WidgetTester tester) async {
      bool endSessionCalled = false;
      bool cancelSessionCalled = false;

      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: InterviewTranscriptPanel(
              messages: const [],
              timerText: '00:45',
              onEndSession: () => endSessionCalled = true,
              onCancelSession: () => cancelSessionCalled = true,
            ),
          ),
        ),
      );

      // Open dialog
      await tester.tap(find.text('End'));
      await tester.pumpAndSettle();

      // Tap 'Continue Practice'
      await tester.tap(find.text('Continue Practice'));
      await tester.pumpAndSettle();

      // Dialog dismissed, neither callback triggered
      expect(cancelSessionCalled, isFalse);
      expect(endSessionCalled, isFalse);
      expect(find.text('End Session?'), findsNothing);
    });

    testWidgets('End Session button triggers onEndSession callback',
        (WidgetTester tester) async {
      bool endSessionCalled = false;
      bool cancelSessionCalled = false;

      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: InterviewTranscriptPanel(
              messages: const [],
              timerText: '02:10',
              onEndSession: () => endSessionCalled = true,
              onCancelSession: () => cancelSessionCalled = true,
            ),
          ),
        ),
      );

      // Open dialog
      await tester.tap(find.text('End'));
      await tester.pumpAndSettle();

      // Tap 'End Session' (elevated button inside dialog)
      await tester.tap(find.widgetWithText(ElevatedButton, 'End Session'));
      await tester.pumpAndSettle();

      expect(endSessionCalled, isTrue);
      expect(cancelSessionCalled, isFalse);
      expect(find.text('End Session?'), findsNothing);
    });

    testWidgets('Tapping sidebar buttons (Sessions, Progress, Profile, Settings) on Session screen opens confirmation dialog',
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

      await tester.pumpWidget(
        GetMaterialApp(
          getPages: AppPages.routes,
          home: const InterviewSessionView(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 1. Tap Progress on sidebar
      await tester.tap(find.text('Progress'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Confirmation dialog should appear with 3 buttons
      expect(find.text('End Session?'), findsOneWidget);
      expect(find.text('Continue Practice'), findsOneWidget);
      expect(find.text('Cancel Session'), findsOneWidget);
      expect(find.text('End Session'), findsOneWidget);

      // Tap 'Continue Practice' -> closes dialog, stays in session
      await tester.tap(find.text('Continue Practice'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End Session?'), findsNothing);

      // 2. Tap Profile on sidebar
      await tester.tap(find.text('Profile'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End Session?'), findsOneWidget);

      // Tap 'Continue Practice'
      await tester.tap(find.text('Continue Practice'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End Session?'), findsNothing);

      // 3. Tap Settings on sidebar
      await tester.tap(find.text('Settings'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End Session?'), findsOneWidget);

      // Tap 'Continue Practice'
      await tester.tap(find.text('Continue Practice'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End Session?'), findsNothing);

      // 4. Tap Sessions on sidebar
      await tester.tap(find.text('Sessions'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End Session?'), findsOneWidget);

      // Tap 'Cancel Session' on sidebar navigation confirmation
      final countBefore = homeController.recentChats.length;
      await tester.tap(find.text('Cancel Session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End Session?'), findsNothing);
      expect(homeController.recentChats.length, equals(countBefore));
      expect(homeController.selectedTab.value, equals(SidebarTab.sessions));
    });

    testWidgets('Tapping End Session on sidebar navigation confirmation ends session with progress saved',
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

      await tester.pumpWidget(
        GetMaterialApp(
          getPages: AppPages.routes,
          home: const InterviewSessionView(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Tap Progress on sidebar
      await tester.tap(find.text('Progress'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('End Session?'), findsOneWidget);

      // Tap 'End Session' (elevated button inside dialog)
      final countBefore = homeController.recentChats.length;
      await tester.tap(find.widgetWithText(ElevatedButton, 'End Session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Dialog dismissed, session saved to recent chats, navigated to Review & Feedback
      expect(find.text('End Session?'), findsNothing);
      expect(homeController.recentChats.length, equals(countBefore + 1));
      expect(find.byType(ReviewFeedbackView), findsOneWidget);
    });
  });
}
