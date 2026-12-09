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
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/tts_service.dart';

class _TtsTestAiService extends AiService {
  @override
  bool get isConfigured => true;

  @override
  Stream<String> streamInitialQuestion({
    SessionController? sessionController,
    String? candidateName,
    int totalTarget = 8,
  }) async* {
    yield 'Welcome! Tell me about your recent Flutter experience.';
  }
}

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

    test('TtsSpeechPreprocessor refines text for natural human pronunciation and clarity', () {
      // Markdown stripping and acronym spacing
      final sample1 = "**Welcome!** Let's test `BLoC` and `GetX` architecture in DuTalk.";
      final processed1 = TtsSpeechPreprocessor.prepareForSpeech(sample1);
      expect(processed1, contains('Welcome!'));
      expect(processed1, contains('Block'));
      expect(processed1, contains('Get X'));
      expect(processed1, contains('Du Talk'));
      expect(processed1, isNot(contains('**')));
      expect(processed1, isNot(contains('`')));

      // Abbreviation expansion and conversational phrasing
      final sample2 = "You spoke at 140 wpm, e.g. pacing was 95% on Question No. 1 (9/10).";
      final processed2 = TtsSpeechPreprocessor.prepareForSpeech(sample2);
      expect(processed2, contains('140 words per minute'));
      expect(processed2, contains('for example'));
      expect(processed2, contains('95 percent'));
      expect(processed2, contains('Question Number 1'));
      expect(processed2, contains('9 out of 10'));

      // Technical terms and cadence
      final sample3 = "AI coach feedback: STT and TTS performance is 1.5x faster—great job...";
      final processed3 = TtsSpeechPreprocessor.prepareForSpeech(sample3);
      expect(processed3, contains('A I'));
      expect(processed3, contains('S T T'));
      expect(processed3, contains('T T S'));
      expect(processed3, contains('1.5 times'));
      expect(processed3.endsWith('.'), isTrue);
    });

    test('Windows voice ranking prefers resonant OneCore Mark over legacy David', () {
      final tts = TtsService();
      Get.put<TtsService>(tts);
      tts.initSync();

      final windowsVoices = [
        {
          'name': 'Microsoft David',
          'locale': 'en-US',
          'gender': 'male',
          'identifier': 'MSTTS_V110_enUS_DavidM',
        },
        {
          'name': 'Microsoft Mark',
          'locale': 'en-US',
          'gender': 'male',
          'identifier': 'MSTTS_V110_enUS_MarkM',
        },
      ];

      final bestMale = tts.findBestVoiceForGender(CoachVoiceGender.male, windowsVoices);
      expect(bestMale, isNotNull);
      expect(bestMale!['name'], equals('Microsoft Mark'));
    });

    test('macOS voice ranking prioritizes Alex and Premium over robotic novelty voices', () {
      final tts = TtsService();
      Get.put<TtsService>(tts);
      tts.initSync();

      final macVoices = [
        {
          'name': 'Fred',
          'locale': 'en-US',
          'gender': 'male',
          'identifier': 'com.apple.speech.synthesis.voice.Fred',
        },
        {
          'name': 'Alex',
          'locale': 'en-US',
          'gender': 'male',
          'identifier': 'com.apple.speech.synthesis.voice.Alex',
        },
        {
          'name': 'Samantha',
          'locale': 'en-US',
          'gender': 'female',
          'quality': 'compact',
          'identifier': 'com.apple.voice.compact.en-US.Samantha',
        },
        {
          'name': 'Ava (Premium)',
          'locale': 'en-US',
          'gender': 'female',
          'quality': 'premium',
          'identifier': 'com.apple.voice.premium.en-US.Ava',
        },
      ];

      final bestMale = tts.findBestVoiceForGender(CoachVoiceGender.male, macVoices);
      expect(bestMale, isNotNull);
      expect(bestMale!['name'], equals('Alex'));

      final bestFemale = tts.findBestVoiceForGender(CoachVoiceGender.female, macVoices);
      expect(bestFemale, isNotNull);
      expect(bestFemale!['name'], equals('Ava (Premium)'));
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

      Get.put<AiService>(_TtsTestAiService(), permanent: true);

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
      // Allow initial auto-spoken greeting to complete before testing manual "Read aloud"
      await tester.pump(const Duration(seconds: 4));

      final tts = Get.find<TtsService>();
      final sessionCtrl = Get.find<InterviewSessionController>();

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

    testWidgets('Tapping sidebar buttons or End button immediately stops ongoing TTS playback',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Get.put<AiService>(_TtsTestAiService(), permanent: true);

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
      // Allow initial auto-spoken greeting to complete before testing manual "Read aloud"
      await tester.pump(const Duration(seconds: 4));

      final tts = Get.find<TtsService>();

      // 1. Start speaking and verify TTS is playing
      await tts.speak('Sample AI interview question text for testing');
      expect(tts.isPlaying.value, isTrue);

      // 2. Tap End button in transcript panel header -> TTS stops immediately
      final endButton = find.widgetWithText(InkWell, 'End');
      expect(endButton, findsOneWidget);
      await tester.tap(endButton);
      await tester.pump();

      expect(tts.isPlaying.value, isFalse);
      expect(find.text('End Session?'), findsOneWidget);

      // Close confirmation dialog by continuing practice
      await tester.tap(find.text('Continue Practice'));
      await tester.pump(const Duration(milliseconds: 300));

      // 3. Start speaking again
      await tts.speak('Another AI interview question text for testing');
      expect(tts.isPlaying.value, isTrue);

      // 4. Tap sidebar tab (Settings) -> TTS stops immediately
      final settingsTab = find.text('Settings');
      expect(settingsTab, findsOneWidget);
      await tester.tap(settingsTab);
      await tester.pump();

      expect(tts.isPlaying.value, isFalse);
      expect(find.text('End Session?'), findsOneWidget);

      // Cancel session
      await tester.tap(find.text('Cancel Session'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tts.isPlaying.value, isFalse);
    });
  });
}
