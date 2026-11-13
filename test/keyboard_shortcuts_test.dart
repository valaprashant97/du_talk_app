import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/views/interview_session_view.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';
import 'package:du_talk_app/app/services/tts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() {
    if (Get.isRegistered<InterviewSessionController>()) {
      Get.find<InterviewSessionController>().onClose();
    }
    if (Get.isRegistered<TtsService>()) {
      Get.find<TtsService>().stop();
    }
    Get.reset();
  });

  group('Interview Session Global Keyboard Shortcuts Tests', () {
    testWidgets('Space key toggles microphone recording on and off without mouse clicks', (tester) async {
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

      final ttsService = TtsService();
      Get.put<TtsService>(ttsService, permanent: true);

      await tester.pumpWidget(
        GetMaterialApp(
          getPages: AppPages.routes,
          home: const InterviewSessionView(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(interviewController.isListening.value, isFalse);

      // 1. Press Space -> turns mic ON
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(interviewController.isListening.value, isTrue);

      // 2. Press Space again -> turns mic OFF
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(interviewController.isListening.value, isFalse);

      interviewController.onClose();
      await ttsService.stop();
      await tester.pump();
    });

    testWidgets('Escape key opens End Session confirmation dialog without mouse clicks', (tester) async {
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

      final ttsService = TtsService();
      Get.put<TtsService>(ttsService, permanent: true);

      await tester.pumpWidget(
        GetMaterialApp(
          getPages: AppPages.routes,
          home: const InterviewSessionView(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('End Session?'), findsNothing);

      // Press Escape key -> opens confirmation dialog
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('End Session?'), findsOneWidget);

      // Pressing Escape while dialog is already open does NOT open duplicate dialogs
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('End Session?'), findsOneWidget);

      // Tap 'Continue Practice' to close dialog
      final continueBtn = find.text('Continue Practice');
      expect(continueBtn, findsOneWidget);
      await tester.tap(continueBtn, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('End Session?'), findsNothing);

      interviewController.onClose();
      await ttsService.stop();
      await tester.pump();
    });

    testWidgets('Space key while typing in answer text field does NOT toggle microphone', (tester) async {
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

      final ttsService = TtsService();
      Get.put<TtsService>(ttsService, permanent: true);

      await tester.pumpWidget(
        GetMaterialApp(
          getPages: AppPages.routes,
          home: const InterviewSessionView(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Focus the text field
      final textFieldFinder = find.byType(TextField);
      expect(textFieldFinder, findsOneWidget);
      await tester.tap(textFieldFinder);
      await tester.pump();

      expect(interviewController.isListening.value, isFalse);

      // Enter text and type space in TextField
      await tester.enterText(textFieldFinder, 'Hello');
      await tester.pump();

      // Press Space while text field is focused
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      // Microphone should NOT have toggled on
      expect(interviewController.isListening.value, isFalse);

      interviewController.onClose();
      await ttsService.stop();
      await tester.pump();
    });
  });
}
