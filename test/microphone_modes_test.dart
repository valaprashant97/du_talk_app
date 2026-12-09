import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:record/record.dart';
import 'package:du_talk_app/app/core/constants/stt_constants.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/core/utils/audio_vad_analyzer.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/views/interview_session_view.dart';
import 'package:du_talk_app/app/modules/interview_session/widgets/interview_main_panel.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/tts_service.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';

Uint8List _pcm16ToneBytes({
  required int durationMs,
  double amplitude = 0.25,
  int sampleRate = 16000,
}) {
  final sampleCount = (sampleRate * durationMs) ~/ 1000;
  final bytes = Uint8List(sampleCount * 2);
  final bd = ByteData.sublistView(bytes);
  for (var i = 0; i < sampleCount; i++) {
    final s = (math.sin(2 * math.pi * 220 * i / sampleRate) * amplitude * 32767)
        .round()
        .clamp(-32768, 32767);
    bd.setInt16(i * 2, s, Endian.little);
  }
  return bytes;
}

Uint8List _pcm16SilenceBytes({required int durationMs, int sampleRate = 16000}) {
  final sampleCount = (sampleRate * durationMs) ~/ 1000;
  return Uint8List(sampleCount * 2);
}

class _FakeRecorder implements AudioRecorder {
  StreamController<Uint8List>? _streamCtrl;
  bool recording = false;

  @override
  Future<bool> hasPermission({bool request = true}) async => true;

  @override
  Future<bool> isRecording() async => recording;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    recording = true;
    _streamCtrl = StreamController<Uint8List>();
    return _streamCtrl!.stream;
  }

  void pushAudio(Uint8List chunk) {
    if (_streamCtrl != null && !_streamCtrl!.isClosed) {
      _streamCtrl!.add(chunk);
    }
  }

  @override
  Future<String?> stop() async {
    recording = false;
    await _streamCtrl?.close();
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AutoModeAiService extends AiService {
  int streamCalls = 0;
  final List<String> receivedInputs = [];

  @override
  bool get isConfigured => true;

  @override
  Stream<String> streamInitialQuestion({
    SessionController? sessionController,
    String? candidateName,
    int totalTarget = 8,
  }) async* {
    yield 'Welcome! Tell me about yourself.';
  }

  @override
  Stream<String> streamSessionReply({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    int totalTarget = 8,
  }) async* {
    streamCalls++;
    receivedInputs.add(userInput);
    yield 'Great! ';
    yield 'Tell me more about that.';
  }
}

class _AutoModeSttService extends WhisperSttService {
  String? nextResult;
  bool? lastAutoEndOnSilence;

  _AutoModeSttService() {
    isModelReady.value = true;
  }

  @override
  Future<bool> startRecording({bool? autoEndOnSilence}) async {
    if (autoEndOnSilence != null) {
      lastAutoEndOnSilence = autoEndOnSilence;
      setAutoEndOnSpeechSilence(autoEndOnSilence);
    }
    sttState.value = SttState.recording;
    return true;
  }

  @override
  Future<String?> stopAndTranscribe() async {
    sttState.value = SttState.idle;
    return nextResult;
  }

  @override
  Future<void> cancelRecording() async {
    sttState.value = SttState.idle;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() async {
    if (Get.isRegistered<TtsService>()) {
      await Get.find<TtsService>().stop();
    }
    if (Get.isRegistered<InterviewSessionController>()) {
      Get.find<InterviewSessionController>().onClose();
    }
    Get.reset();
  });

  group('VAD Live End-of-Speech & WhisperSttService Auto-End Tests', () {
    test('LiveVadRecorderBuffer detects end-of-speech only after >=350ms speech and >=1500ms trailing silence', () {
      final live = LiveVadRecorderBuffer(config: const VadConfig());

      // Ambient calibration silence (400 ms)
      live.addChunk(_pcm16SilenceBytes(durationMs: 400));
      expect(live.hasDetectedSpeech, isFalse);
      expect(live.isEndOfSpeechDetected(), isFalse);

      // Too short speech (200 ms) + 1600 ms silence -> not sufficient speech
      live.addChunk(_pcm16ToneBytes(durationMs: 200));
      live.addChunk(_pcm16SilenceBytes(durationMs: 1600));
      expect(live.hasSufficientSpeech, isFalse);
      expect(live.isEndOfSpeechDetected(), isFalse);

      // Additional 300 ms speech resets trailing silence
      live.addChunk(_pcm16ToneBytes(durationMs: 300));
      expect(live.hasSufficientSpeech, isTrue);
      expect(live.trailingSilenceMs, equals(0));
      expect(live.isEndOfSpeechDetected(), isFalse);

      // 1000 ms pause -> still under 1500 ms threshold
      live.addChunk(_pcm16SilenceBytes(durationMs: 1000));
      expect(live.isEndOfSpeechDetected(), isFalse);

      // Remaining 600 ms pause -> triggers end-of-speech!
      live.addChunk(_pcm16SilenceBytes(durationMs: 600));
      expect(live.isEndOfSpeechDetected(), isTrue);
    });

    test('WhisperSttService fires onSpeechEndDetected in Auto Mode after speech + trailing silence', () async {
      final recorder = _FakeRecorder();
      final stt = WhisperSttService(customRecorder: recorder);
      stt.isModelReady.value = true;

      var speechEndCount = 0;
      stt.onSpeechEndDetected = () => speechEndCount++;

      final started = await stt.startRecording(autoEndOnSilence: true);
      expect(started, isTrue);

      recorder.pushAudio(_pcm16SilenceBytes(durationMs: 400));
      recorder.pushAudio(_pcm16ToneBytes(durationMs: 500));
      recorder.pushAudio(_pcm16SilenceBytes(durationMs: 1600));

      // Wait for the 250 ms periodic silence monitor tick
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(speechEndCount, equals(1));

      await stt.cancelRecording();
      stt.onClose();
    });
  });

  group('Manual & Auto Microphone Mode Controller Tests', () {
    test('Defaults to Manual Mode and does NOT auto-enable mic after AI finishes speaking', () async {
      final mockAi = _AutoModeAiService();
      final mockStt = _AutoModeSttService();
      final tts = TtsService()..initSync();
      final sessionCtrl = SessionController();
      final profileCtrl = ProfileController();

      Get.put<AiService>(mockAi, permanent: true);
      Get.put<WhisperSttService>(mockStt, permanent: true);
      Get.put<TtsService>(tts, permanent: true);
      Get.put<SessionController>(sessionCtrl, permanent: true);
      Get.put<ProfileController>(profileCtrl, permanent: true);

      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);

      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.manual));
      expect(ctrl.isAutoMicMode, isFalse);

      for (var i = 0; i < 100 && tts.isPlaying.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(tts.isPlaying.value, isFalse);
      expect(ctrl.isListening.value, isFalse);
    });

    test('Auto Mode activates mic, auto-submits on speech end, avoids recording during AI TTS, and reactivates mic', () async {
      final mockAi = _AutoModeAiService();
      final mockStt = _AutoModeSttService();
      final tts = TtsService()..initSync();
      final sessionCtrl = SessionController();
      final profileCtrl = ProfileController();

      Get.put<AiService>(mockAi, permanent: true);
      Get.put<WhisperSttService>(mockStt, permanent: true);
      Get.put<TtsService>(tts, permanent: true);
      Get.put<SessionController>(sessionCtrl, permanent: true);
      Get.put<ProfileController>(profileCtrl, permanent: true);

      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      // Switch to Auto Mode while idle -> activates mic automatically
      await ctrl.setMicrophoneMode(MicrophoneMode.auto);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.auto));
      expect(ctrl.modeSwitchFeedback.value, equals('Auto Mode'));
      expect(ctrl.isListening.value, isTrue);

      // Simulate end-of-speech VAD callback -> stops, transcribes, sends to AI
      mockStt.nextResult = 'I use GetX for state management.';
      mockStt.onSpeechEndDetected?.call();
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(mockAi.streamCalls, equals(1));
      expect(mockAi.receivedInputs.single, equals('I use GetX for state management.'));
      // Must NOT listen while AI TTS is speaking
      expect(tts.isPlaying.value, isTrue);
      expect(ctrl.isListening.value, isFalse);

      // Wait for AI TTS to complete -> Auto Mode reactivates mic automatically
      for (var i = 0; i < 100 && tts.isPlaying.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(tts.isPlaying.value, isFalse);
      expect(ctrl.isListening.value, isTrue);
    });

    test('Switching modes preserves active session and conversation history', () async {
      final mockAi = _AutoModeAiService();
      final mockStt = _AutoModeSttService();
      final tts = TtsService()..initSync();

      Get.put<AiService>(mockAi, permanent: true);
      Get.put<WhisperSttService>(mockStt, permanent: true);
      Get.put<TtsService>(tts, permanent: true);
      Get.put<SessionController>(SessionController(), permanent: true);
      Get.put<ProfileController>(ProfileController(), permanent: true);

      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      await ctrl.submitUserMessage('I built desktop apps in Flutter.');
      await tts.stop();
      final msgCountBefore = ctrl.transcriptMessages.length;

      await ctrl.toggleMicrophoneMode();
      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.auto));
      expect(ctrl.transcriptMessages.length, equals(msgCountBefore));

      await ctrl.toggleMicrophoneMode();
      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.manual));
      expect(ctrl.transcriptMessages.length, equals(msgCountBefore));
    });
  });

  group('2-Second Long-Press Gesture & Mode Indicator UI Tests', () {
    testWidgets('Normal tap toggles mic without switching mode; <2s hold does not switch; 2s hold switches mode', (WidgetTester tester) async {
      var tapCount = 0;
      var switchCount = 0;
      var mode = MicrophoneMode.manual;
      String? feedback;

      Widget buildSubject() => MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  return InterviewMainPanel(
                    questionText: 'Tell me about yourself.',
                    isModelReady: true,
                    microphoneMode: mode,
                    modeSwitchFeedback: feedback,
                    onMicToggle: (_) => tapCount++,
                    onMicrophoneModeSwitch: () {
                      setState(() {
                        switchCount++;
                        mode = mode == MicrophoneMode.manual
                            ? MicrophoneMode.auto
                            : MicrophoneMode.manual;
                        feedback = mode.label;
                      });
                    },
                  );
                },
              ),
            ),
          );

      await tester.pumpWidget(buildSubject());
      await tester.pump();

      expect(find.text('Manual Mode'), findsOneWidget);
      expect(find.text('Microphone ready — Tap to speak'), findsOneWidget);

      final micFinder = find.byIcon(Icons.mic_rounded);

      // 1. Normal single tap -> triggers mic tap, does NOT switch mode
      await tester.tap(micFinder);
      await tester.pump();
      expect(tapCount, equals(1));
      expect(switchCount, equals(0));
      expect(mode, equals(MicrophoneMode.manual));

      // 2. Partial hold (1200 ms < 2000 ms) -> cancels cleanly, does NOT switch mode
      final shortHold = await tester.startGesture(tester.getCenter(micFinder));
      await tester.pump(const Duration(milliseconds: 1200));
      await shortHold.up();
      await tester.pump();
      expect(switchCount, equals(0));
      expect(mode, equals(MicrophoneMode.manual));

      // 3. Full 2-second hold (2050 ms) -> switches to Auto Mode and shows toast
      final fullHold = await tester.startGesture(tester.getCenter(micFinder));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 1500));
      await fullHold.up();
      await tester.pump(const Duration(milliseconds: 250));

      expect(switchCount, equals(1));
      expect(mode, equals(MicrophoneMode.auto));
      expect(find.text('Switched to Auto Mode'), findsOneWidget);
      expect(find.text('Auto Mode — Speak when ready'), findsOneWidget);

      // 4. Second 2-second hold -> switches back to Manual Mode
      final backHold = await tester.startGesture(tester.getCenter(micFinder));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 1500));
      await backHold.up();
      await tester.pump(const Duration(milliseconds: 250));

      expect(switchCount, equals(2));
      expect(mode, equals(MicrophoneMode.manual));
      expect(find.text('Switched to Manual Mode'), findsOneWidget);
    });

    testWidgets('InterviewSessionView renders Manual Mode by default and updates on 2s hold', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mockAi = _AutoModeAiService();
      final mockStt = _AutoModeSttService();
      final tts = TtsService()..initSync();
      final homeCtrl = HomeController();
      final sessionCtrl = SessionController();
      final profileCtrl = ProfileController();

      Get.put<AiService>(mockAi, permanent: true);
      Get.put<WhisperSttService>(mockStt, permanent: true);
      Get.put<TtsService>(tts, permanent: true);
      Get.put<HomeController>(homeCtrl, permanent: true);
      Get.put<SessionController>(sessionCtrl, permanent: true);
      Get.put<ProfileController>(profileCtrl, permanent: true);
      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);

      await tester.pumpWidget(
        GetMaterialApp(
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const InterviewSessionView(),
        ),
      );
      await tester.pump();
      await tts.stop();
      await tester.pump();

      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.manual));
      expect(find.text('Manual Mode'), findsOneWidget);

      final micFinder = find.byIcon(Icons.mic_rounded);
      final hold = await tester.startGesture(tester.getCenter(micFinder));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 1500));
      await hold.up();
      await tester.pump(const Duration(milliseconds: 250));

      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.auto));
      expect(find.text('Switched to Auto Mode'), findsOneWidget);

      // Clean up pending feedback timer
      await tester.pump(const Duration(seconds: 2));
      await tts.stop();
      ctrl.pauseSession();
    });

    testWidgets('Holding Spacebar for 2 seconds switches Manual and Auto modes while short press toggles mic', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mockAi = _AutoModeAiService();
      final mockStt = _AutoModeSttService();
      final tts = TtsService()..initSync();

      Get.put<AiService>(mockAi, permanent: true);
      Get.put<WhisperSttService>(mockStt, permanent: true);
      Get.put<TtsService>(tts, permanent: true);
      Get.put<HomeController>(HomeController(), permanent: true);
      Get.put<SessionController>(SessionController(), permanent: true);
      Get.put<ProfileController>(ProfileController(), permanent: true);
      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);

      await tester.pumpWidget(
        GetMaterialApp(
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const InterviewSessionView(),
        ),
      );
      await tester.pump();
      await tts.stop();
      await tester.pump();

      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.manual));
      expect(ctrl.isListening.value, isFalse);

      // 1. Short Space press (< 500 ms) toggles mic ON then OFF without switching mode
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(ctrl.isListening.value, isTrue);
      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.manual));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(ctrl.isListening.value, isFalse);
      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.manual));

      // 2. Partial Space hold (1100 ms < 2000 ms) aborts cleanly without toggling mic or switching mode
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(ctrl.isListening.value, isFalse);
      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.manual));

      // 3. Full 2-second Space hold switches to Auto Mode + shows toast
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 250));

      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.auto));
      expect(find.text('Switched to Auto Mode'), findsOneWidget);

      // 4. Another 2-second Space hold switches back to Manual Mode
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 250));

      expect(ctrl.microphoneMode.value, equals(MicrophoneMode.manual));
      expect(find.text('Switched to Manual Mode'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tts.stop();
      ctrl.pauseSession();
    });
  });
}
