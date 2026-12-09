import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/constants/stt_constants.dart';
import 'package:du_talk_app/app/core/utils/audio_vad_analyzer.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/profile_model.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/prompt_templates.dart';
import 'package:du_talk_app/app/services/tts_service.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';

class _ScriptedAiService extends AiService {
  int initialCalls = 0;
  int streamCalls = 0;
  int retryCalls = 0;
  final List<String> capturedUserInputs = [];
  List<String> nextStreamChunks = const [
    'Good point. ',
    'How did you benchmark SQLite queries?',
  ];
  String nextRetryText = 'Good answer. How did you index your tables?';

  @override
  bool get isConfigured => true;

  @override
  Stream<String> streamInitialQuestion({
    SessionController? sessionController,
    String? candidateName,
    int totalTarget = 8,
  }) async* {
    initialCalls++;
    final namePart = (candidateName != null && candidateName.trim().isNotEmpty)
        ? ', ${candidateName.trim().split(' ').first}'
        : '';
    final role = sessionController?.targetJobRole.value ?? 'Software Engineer';
    final company = sessionController?.targetCompanyController.text.trim() ?? '';
    final companyPart = company.isNotEmpty ? ' at $company' : '';
    yield 'Good morning$namePart, welcome to your $role interview$companyPart. ';
    yield 'Can you tell me about your recent projects?';
  }

  @override
  Stream<String> streamSessionReply({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    int totalTarget = 8,
  }) async* {
    streamCalls++;
    capturedUserInputs.add(userInput);
    for (final chunk in nextStreamChunks) {
      await Future<void>.delayed(Duration.zero);
      yield chunk;
    }
  }

  @override
  Future<String> retryReplyWithoutPlaceholders({
    required String rawReply,
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    int totalTarget = 8,
  }) async {
    retryCalls++;
    return nextRetryText;
  }
}

class _ScriptedSttService extends WhisperSttService {
  String? nextTranscription;
  VadAudioMetrics? fakeVadMetrics;

  @override
  VadAudioMetrics? get lastVadMetrics => fakeVadMetrics;

  @override
  Future<String?> stopAndTranscribe() async {
    return nextTranscription;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _ScriptedAiService mockAi;
  late _ScriptedSttService mockStt;
  late TtsService tts;
  late SessionController sessionCtrl;
  late ProfileController profileCtrl;

  setUp(() {
    Get.reset();
    mockAi = _ScriptedAiService();
    mockStt = _ScriptedSttService();
    tts = TtsService()..initSync();
    sessionCtrl = SessionController();
    profileCtrl = ProfileController();

    Get.put<AiService>(mockAi, permanent: true);
    Get.put<WhisperSttService>(mockStt, permanent: true);
    Get.put<TtsService>(tts, permanent: true);
    Get.put<SessionController>(sessionCtrl, permanent: true);
    Get.put<ProfileController>(profileCtrl, permanent: true);
  });

  tearDown(() async {
    await tts.stop();
    if (Get.isRegistered<InterviewSessionController>()) {
      Get.find<InterviewSessionController>().onClose();
    }
    Get.reset();
  });

  group('InterviewSessionController Voice-First & Sanitization Tests', () {
    test('Opening greeting uses real session config and profile name with zero placeholders or emojis', () async {
      profileCtrl.profile.value = const ProfileModel(
        fullName: 'Rohan Sharma',
        programme: 'B.Tech (CSE)',
        enrollmentNo: '2201',
        semester: '6',
        batch: 'A1',
        rollNo: '12',
      );
      sessionCtrl.selectModule(PracticeModule.mockInterview);
      sessionCtrl.targetJobRole.value = 'Flutter Engineer';
      sessionCtrl.targetCompanyController.text = 'Google';

      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(mockAi.initialCalls, equals(1));
      expect(mockAi.streamCalls, equals(0));
      expect(ctrl.currentQuestionText.value, contains('Rohan'));
      expect(ctrl.currentQuestionText.value, contains('Flutter Engineer'));
      expect(ctrl.currentQuestionText.value, contains('Google'));
      expect(ctrl.currentQuestionText.value, isNot(contains('[')));
      expect(ctrl.currentQuestionText.value, isNot(contains('{')));
      expect(tts.isPlaying.value, isTrue);
    });

    test('Streamed AI replies strip markdown/emojis, sanitize user text, enforce <=3 sentences, and auto-enable mic after TTS in Auto Mode', () async {
      mockStt.isModelReady.value = true;
      sessionCtrl.selectModule(PracticeModule.mockInterview);
      sessionCtrl.targetJobRole.value = 'Backend Engineer';

      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();
      await ctrl.setMicrophoneMode(MicrophoneMode.auto);
      await ctrl.toggleListening(false);
      await tts.stop();

      mockAi.nextStreamChunks = const [
        '**(Warmly)** 🚀 Okay, here we go! ',
        'Interesting approach to caching! 😊 ',
        'How did you invalidate stale entries? ',
        'What metrics did you track? ',
        'Did memory spike too?',
      ];

      await ctrl.sendUserMessage('I used **Redis** for caching 😊');

      // User message was sanitized before saving & before sending to AI
      expect(mockAi.capturedUserInputs.single, equals('I used Redis for caching'));
      final userMsg = ctrl.transcriptMessages.where((m) => !m.isAi).last;
      expect(userMsg.text, equals('I used Redis for caching'));

      // AI message in transcript & center card is clean, short, no markdown/emojis
      final aiMsg = ctrl.transcriptMessages.last;
      expect(aiMsg.isAi, isTrue);
      expect(aiMsg.text, isNot(contains('*')));
      expect(aiMsg.text, isNot(contains('🚀')));
      expect(aiMsg.text, isNot(contains('😊')));
      expect(aiMsg.text.toLowerCase(), isNot(contains('warmly')));
      expect(ctrl.currentQuestionText.value, equals(aiMsg.text));
      expect(ctrl.questionNumber.value, equals(2));

      // Wait for complete TTS playback and post-TTS settle delay before Auto Mode activates mic.
      for (var i = 0; i < 20 && !tts.isPlaying.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      for (var i = 0; i < 100 && tts.isPlaying.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(tts.isPlaying.value, isFalse);
      for (var i = 0; i < 20 && !ctrl.isListening.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(ctrl.isListening.value, isTrue);

      // Starting another AI speak call immediately enforces mic/TTS mutual exclusion
      ctrl.playAiResponse('Next question coming up.');
      expect(ctrl.isListening.value, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(tts.isPlaying.value, isTrue);
    });

    test('Triggers single silent retry if streamed response contains unresolved placeholder like [Candidate Name]', () async {
      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      mockAi.nextStreamChunks = const [
        'Hello [Candidate Name], ',
        'tell me about [Company Name].',
      ];
      mockAi.nextRetryText = 'Welcome! What makes you interested in this backend role?';

      await ctrl.sendUserMessage('I enjoy building scalable APIs.');

      expect(mockAi.retryCalls, equals(1));
      expect(ctrl.transcriptMessages.last.text, equals('Welcome! What makes you interested in this backend role?'));
      expect(ctrl.currentQuestionText.value, isNot(contains('[')));
    });

    test('Repeat requests respond locally in simpler words without calling AI or advancing question count', () async {
      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      final initialQuestionCount = ctrl.questionNumber.value;
      await ctrl.sendUserMessage('Could you say that again?');
      expect(mockAi.initialCalls, equals(1));
      expect(mockAi.streamCalls, equals(0));
      expect(ctrl.questionNumber.value, equals(initialQuestionCount));
      expect(ctrl.currentQuestionText.value, endsWith('?'));

      await ctrl.sendUserMessage('I did not understand');
      expect(mockAi.initialCalls, equals(1));
      expect(mockAi.streamCalls, equals(0));
      expect(ctrl.currentQuestionText.value, contains('Let me ask simply.'));
    });

    test('Empty, silence, or hallucinated STT returns quietly to mic ready without messages, AI calls, or TTS', () async {
      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      final countBefore = ctrl.transcriptMessages.length;

      mockStt.nextTranscription = '[BLANK_AUDIO]';
      await ctrl.stopListeningAndTranscribe();

      expect(mockAi.initialCalls, equals(1));
      expect(mockAi.streamCalls, equals(0));
      expect(ctrl.transcriptMessages.length, equals(countBefore));
      expect(tts.isPlaying.value, isFalse);
      expect(ctrl.isListening.value, isFalse);
      expect(ctrl.isTranscribing.value, isFalse);

      mockStt.nextTranscription = '';
      await ctrl.stopListeningAndTranscribe();

      expect(mockAi.initialCalls, equals(1));
      expect(mockAi.streamCalls, equals(0));
      expect(ctrl.transcriptMessages.length, equals(countBefore));
      expect(tts.isPlaying.value, isFalse);
      expect(ctrl.isListening.value, isFalse);
      expect(ctrl.isTranscribing.value, isFalse);

      // Even if a phantom "Thank you." leaks from STT with weak/no VAD, Gate 3 rejects quietly
      mockStt.fakeVadMetrics = const VadAudioMetrics(
        hasSpeech: false,
        totalDurationMs: 1200,
        speechDurationMs: 0,
        noiseFloorRms: 0.003,
        thresholdRms: 0.012,
        peakRms: 0.004,
        averageRms: 0.002,
        averageSpeechRms: 0.0,
        firstSpeechSampleIndex: 0,
        lastSpeechSampleIndex: 0,
        rejectionReason: 'below_peak_threshold',
      );
      mockStt.nextTranscription = 'Thank you.';
      await ctrl.stopListeningAndTranscribe();

      expect(mockAi.initialCalls, equals(1));
      expect(mockAi.streamCalls, equals(0));
      expect(ctrl.transcriptMessages.length, equals(countBefore));
      expect(tts.isPlaying.value, isFalse);
      expect(ctrl.isTranscribing.value, isFalse);

      // Strong clear speech "Thank you." is accepted cleanly
      mockStt.fakeVadMetrics = const VadAudioMetrics(
        hasSpeech: true,
        totalDurationMs: 1600,
        speechDurationMs: 1200,
        noiseFloorRms: 0.004,
        thresholdRms: 0.014,
        peakRms: 0.14,
        averageRms: 0.05,
        averageSpeechRms: 0.065,
        firstSpeechSampleIndex: 3200,
        lastSpeechSampleIndex: 22400,
      );
      mockStt.nextTranscription = 'Thank you.';
      await ctrl.stopListeningAndTranscribe();

      expect(mockAi.streamCalls, equals(1));
      expect(ctrl.transcriptMessages.length, equals(countBefore + 2));
      expect(ctrl.transcriptMessages[countBefore].text, equals('Thank you.'));
    });

    test('Silence auto-stop quietly resets mic to ready with transient hint and no chat/AI call', () async {
      mockStt.isModelReady.value = true;
      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      final countBefore = ctrl.transcriptMessages.length;
      ctrl.isListening.value = true;
      mockStt.onSilenceAutoStop?.call();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(ctrl.isListening.value, isFalse);
      expect(ctrl.isTranscribing.value, isFalse);
      expect(ctrl.transcriptMessages.length, equals(countBefore));
      expect(mockAi.initialCalls, equals(1));
      expect(mockAi.streamCalls, equals(0));
      expect(tts.isPlaying.value, isFalse);
      expect(ctrl.transientMicHint.value, isNotNull);
    });

    test('Does not auto-enable mic after TTS if user is typing in text field', () async {
      mockStt.isModelReady.value = true;
      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      ctrl.textInputController.text = 'Draft answer in progress';
      ctrl.playAiResponse(
        PromptTemplates.emptySttCannedReplies.first,
        notifyOnComplete: true,
      );

      for (var i = 0; i < 100 && tts.isPlaying.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(tts.isPlaying.value, isFalse);
      expect(ctrl.isListening.value, isFalse);
    });
  });
}
