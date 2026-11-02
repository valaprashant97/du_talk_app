import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/widgets/interview_transcript_panel.dart';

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
  });
}
