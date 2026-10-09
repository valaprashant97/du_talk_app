import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/modules/home/bindings/home_binding.dart';
import 'package:du_talk_app/app/modules/home/views/home_view.dart';
import 'package:du_talk_app/app/modules/interview_session/bindings/interview_session_binding.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/views/interview_session_view.dart';
import 'package:du_talk_app/app/modules/settings/controllers/settings_controller.dart';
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

  group('TtsService Unit Tests', () {
    test('Initializes with proper defaults', () {
      final tts = TtsService();
      Get.put<TtsService>(tts);
      tts.initSync();

      expect(tts.voiceVolume.value, equals(0.80));
      expect(tts.speechSpeed.value, equals(1.0));
      expect(tts.selectedVoiceGender.value, equals(CoachVoiceGender.male));
      expect(tts.isMuted.value, isFalse);
      expect(tts.isPlaying.value, isFalse);
      expect(tts.currentlySpeakingId.value, isNull);
    });

    test('Volume mutators clamp and unmute correctly', () {
      final tts = TtsService();
      Get.put<TtsService>(tts);
      tts.initSync();

      tts.setVolume(0.5);
      expect(tts.voiceVolume.value, equals(0.5));

      tts.setVolume(1.5);
      expect(tts.voiceVolume.value, equals(1.0));

      tts.setVolume(-0.2);
      expect(tts.voiceVolume.value, equals(0.0));

      tts.toggleMute();
      expect(tts.isMuted.value, isTrue);

      tts.setVolume(0.7);
      expect(tts.isMuted.value, isFalse);
      expect(tts.voiceVolume.value, equals(0.7));
    });

    test('Speech speed mutator clamps between 0.5 and 2.0', () {
      final tts = TtsService();
      Get.put<TtsService>(tts);
      tts.initSync();

      tts.setSpeechSpeed(1.25);
      expect(tts.speechSpeed.value, equals(1.25));

      tts.setSpeechSpeed(3.0);
      expect(tts.speechSpeed.value, equals(2.0));

      tts.setSpeechSpeed(0.2);
      expect(tts.speechSpeed.value, equals(0.5));
    });

    test('Dynamic voice matching ranks neural/natural voices of correct gender', () async {
      final tts = TtsService();
      Get.put<TtsService>(tts);
      tts.initSync();

      final mockVoices = [
        {
          'name': 'Microsoft David Desktop',
          'locale': 'en-US',
          'gender': 'male',
          'identifier': 'david',
        },
        {
          'name': 'Microsoft Guy Natural (Online)',
          'locale': 'en-US',
          'gender': 'male',
          'identifier': 'guy_natural',
        },
        {
          'name': 'Microsoft Zira Desktop',
          'locale': 'en-US',
          'gender': 'female',
          'identifier': 'zira',
        },
        {
          'name': 'Microsoft Jenny Neural (Online)',
          'locale': 'en-US',
          'gender': 'female',
          'identifier': 'jenny_neural',
        },
        {
          'name': 'French Voice',
          'locale': 'fr-FR',
          'gender': 'female',
          'identifier': 'french',
        },
      ];

      final bestMale = tts.findBestVoiceForGender(CoachVoiceGender.male, mockVoices);
      expect(bestMale, isNotNull);
      expect(bestMale!['name'], equals('Microsoft Guy Natural (Online)'));

      final bestFemale = tts.findBestVoiceForGender(CoachVoiceGender.female, mockVoices);
      expect(bestFemale, isNotNull);
      expect(bestFemale!['name'], equals('Microsoft Jenny Neural (Online)'));

      // Test speak and stop lifecycle
      await tts.speak('Test speech message', utteranceId: 'msg_1');
      expect(tts.isPlaying.value, isTrue);
      expect(tts.currentlySpeakingId.value, equals('msg_1'));

      await tts.stop();
      expect(tts.isPlaying.value, isFalse);
      expect(tts.currentlySpeakingId.value, isNull);
    });

    test('Reset defaults restores all voice settings to default', () {
      final tts = TtsService();
      Get.put<TtsService>(tts);
      tts.initSync();

      tts.setVoiceGender(CoachVoiceGender.female);
      tts.setVolume(0.4);
      tts.setSpeechSpeed(1.75);
      tts.toggleMute();

      expect(tts.selectedVoiceGender.value, equals(CoachVoiceGender.female));
      expect(tts.voiceVolume.value, equals(0.4));
      expect(tts.speechSpeed.value, equals(1.75));
      expect(tts.isMuted.value, isTrue);

      tts.resetDefaults();

      expect(tts.selectedVoiceGender.value, equals(CoachVoiceGender.male));
      expect(tts.voiceVolume.value, equals(0.80));
      expect(tts.speechSpeed.value, equals(1.0));
      expect(tts.isMuted.value, isFalse);
    });
  });

  group('Settings Screen TTS Integration', () {
    testWidgets('Settings voice gender, volume, speed, and Test Voice button work seamlessly',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(
          initialBinding: HomeBinding(),
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const HomeView(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to Settings
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      final settingsCtrl = Get.find<SettingsController>();
      final tts = Get.find<TtsService>();

      expect(find.text('AI Coach Voice'), findsOneWidget);
      expect(find.text('Male Voice'), findsOneWidget);
      expect(find.text('Female Voice'), findsOneWidget);
      expect(find.text('Voice Volume'), findsOneWidget);
      expect(find.text('Speech Speed'), findsOneWidget);
      expect(find.text('Test Voice'), findsOneWidget);

      // Switch to Female
      await tester.ensureVisible(find.text('Female Voice'));
      await tester.tap(find.text('Female Voice'));
      await tester.pumpAndSettle();

      expect(settingsCtrl.selectedVoice.value, equals(CoachVoiceGender.female));
      expect(tts.selectedVoiceGender.value, equals(CoachVoiceGender.female));

      // Test Voice Play
      final testVoiceBtn = find.text('Test Voice');
      await tester.ensureVisible(testVoiceBtn);
      await tester.tap(testVoiceBtn);
      await tester.pump();

      expect(settingsCtrl.isPlayingTestVoice.value, isTrue);
      expect(tts.isPlaying.value, isTrue);
      expect(tts.currentlySpeakingId.value, equals('test_voice'));
      expect(find.text('Stop Voice'), findsOneWidget);

      // Stop Voice
      await tester.tap(find.text('Stop Voice'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(settingsCtrl.isPlayingTestVoice.value, isFalse);
      expect(tts.isPlaying.value, isFalse);
      expect(find.text('Test Voice'), findsOneWidget);
    });
  });

  group('AI Chat Screen (Interview Session) TTS Integration', () {
    testWidgets('Question Card and AI chat bubbles render listen controls and handle speech',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(
          initialBinding: InterviewSessionBinding(),
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const InterviewSessionView(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final tts = Get.find<TtsService>();
      final sessionCtrl = Get.find<InterviewSessionController>();

      // Verify Question Card has "Read Question" button
      expect(find.text('Read Question'), findsOneWidget);

      // Tap "Read Question"
      await tester.tap(find.text('Read Question'));
      await tester.pump();

      expect(tts.isPlaying.value, isTrue);
      expect(tts.currentlySpeakingId.value, equals('main_question'));
      expect(find.text('Stop'), findsWidgets);

      // Stop Question Card playback
      await tester.tap(find.text('Stop').first);
      await tester.pump();

      expect(tts.isPlaying.value, isFalse);
      expect(tts.currentlySpeakingId.value, isNull);

      // Verify transcript bubbles have listen buttons for AI messages
      final listenTooltips = find.byTooltip('Read aloud');
      expect(listenTooltips, findsWidgets);

      // Tap read on first AI message while list is at top
      await tester.tap(listenTooltips.first);
      await tester.pump();

      expect(tts.isPlaying.value, isTrue);
      expect(tts.currentlySpeakingId.value, isNotNull);

      // Speech interruption: activating mic stops TTS speech
      sessionCtrl.toggleListening(true);
      await tester.pump();

      expect(tts.isPlaying.value, isFalse);
      expect(tts.currentlySpeakingId.value, isNull);

      // Reset listening state
      sessionCtrl.toggleListening(false);
      await tester.pump();

      // Stopping via controller
      sessionCtrl.stopSpeech();
      await tester.pump();

      expect(tts.isPlaying.value, isFalse);

      sessionCtrl.onClose();
      await tts.stop();
      await tester.pump();
    });
  });
}
