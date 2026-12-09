import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:record/record.dart';
import 'package:du_talk_app/app/core/constants/stt_constants.dart';
import 'package:du_talk_app/app/core/utils/audio_vad_analyzer.dart';
import 'package:du_talk_app/app/core/utils/transcript_validator.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/tts_service.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';

Int16List _zeros(int durationMs, {int sampleRate = 16000}) {
  return Int16List((sampleRate * durationMs) ~/ 1000);
}

Int16List _whiteNoise(
  int durationMs, {
  double amplitude = 0.003,
  int seed = 7,
  int sampleRate = 16000,
}) {
  final rng = math.Random(seed);
  final count = (sampleRate * durationMs) ~/ 1000;
  final peak = (amplitude * 32767).round();
  return Int16List.fromList(
    List.generate(count, (_) => rng.nextInt(peak * 2 + 1) - peak),
  );
}

Int16List _sineTone(
  int durationMs, {
  double amplitude = 0.20,
  double freqHz = 440,
  int leadingSilenceMs = 0,
  int trailingSilenceMs = 0,
  double noiseAmplitude = 0.0,
  int sampleRate = 16000,
}) {
  final leadSamples = (sampleRate * leadingSilenceMs) ~/ 1000;
  final toneSamples = (sampleRate * durationMs) ~/ 1000;
  final trailSamples = (sampleRate * trailingSilenceMs) ~/ 1000;
  final total = leadSamples + toneSamples + trailSamples;
  final rng = math.Random(19);
  final out = Int16List(total);

  for (var i = 0; i < total; i++) {
    double val = 0.0;
    if (i >= leadSamples && i < leadSamples + toneSamples) {
      val += amplitude * math.sin(2 * math.pi * freqHz * (i - leadSamples) / sampleRate);
    }
    if (noiseAmplitude > 0) {
      val += (rng.nextDouble() * 2 - 1) * noiseAmplitude;
    }
    out[i] = (val * 32767).round().clamp(-32768, 32767);
  }
  return out;
}

Uint8List _int16ToPcmBytes(Int16List samples) {
  final bytes = Uint8List(samples.length * 2);
  final bd = ByteData.sublistView(bytes);
  for (var i = 0; i < samples.length; i++) {
    bd.setInt16(i * 2, samples[i], Endian.little);
  }
  return bytes;
}

class _MockAudioRecorder implements AudioRecorder {
  StreamController<Uint8List>? _ctrl;
  bool _recording = false;
  Uint8List nextPcmBytes = Uint8List(0);
  int startStreamCalls = 0;
  int cancelCalls = 0;
  int stopCalls = 0;

  @override
  Future<bool> hasPermission({bool request = true}) async => true;

  @override
  Future<bool> isRecording() async => _recording;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    startStreamCalls++;
    _recording = true;
    _ctrl = StreamController<Uint8List>();
    // Emit in realistic 20 ms PCM16 chunks
    const chunkBytes = SttConstants.samplesPerFrame * 2;
    scheduleMicrotask(() {
      final ctrl = _ctrl;
      if (ctrl == null || ctrl.isClosed) return;
      for (var i = 0; i < nextPcmBytes.length; i += chunkBytes) {
        final end = math.min(i + chunkBytes, nextPcmBytes.length);
        ctrl.add(Uint8List.sublistView(nextPcmBytes, i, end));
      }
    });
    return _ctrl!.stream;
  }

  @override
  Future<String?> stop() async {
    stopCalls++;
    _recording = false;
    await _ctrl?.close();
    _ctrl = null;
    return null;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
    _recording = false;
    await _ctrl?.close();
    _ctrl = null;
  }

  @override
  Future<void> dispose() async {
    await cancel();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CountingAiService extends AiService {
  int streamCalls = 0;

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
    yield 'Good point. Could you explain your database layer?';
  }
}

class _PipelineSttService extends WhisperSttService {
  _PipelineSttService({super.customRecorder});

  String? simulatedRawWhisperOutput;
  bool shouldForceError = false;
  int whisperInvocations = 0;

  // Exposed test hook simulating the post-Gate-1 transcription step
  Future<String?> runFullGatePipelineFromAudio({
    required Int16List pcmSamples,
    bool expectLatinScript = true,
  }) async {
    final vadResult = AudioVadAnalyzer.analyzePcm16(
      pcmSamples,
      config: activeVadConfig,
    );
    if (!vadResult.hasSpeech) {
      return null;
    }
    whisperInvocations++;
    final raw = simulatedRawWhisperOutput ?? '';
    final validation = TranscriptValidator.validate(
      raw,
      vadMetrics: vadResult.metrics,
      expectLatinScript: expectLatinScript,
    );
    return validation.isValid ? validation.cleanedText : null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Gate 1: AudioVadAnalyzer Synthetic PCM16 Tests', () {
    test('Rejects all-zero silent buffer cleanly', () {
      final res = AudioVadAnalyzer.analyzePcm16(_zeros(2500));

      expect(res.hasSpeech, isFalse);
      expect(res.trimmedSamples, isNull);
      expect(res.trimmedWavBytes, isNull);
      expect(res.metrics.speechDurationMs, equals(0));
      expect(res.metrics.rejectionReason, equals('below_peak_threshold'));
    });

    test('Rejects low-level ambient noise and fan hum', () {
      final lowNoise = _whiteNoise(2500, amplitude: 0.004);
      final resLow = AudioVadAnalyzer.analyzePcm16(lowNoise);
      expect(resLow.hasSpeech, isFalse);
      expect(resLow.trimmedWavBytes, isNull);

      // Calibrated fan hum (~0.015 amplitude): threshold adapts above floor
      final fanHum = _whiteNoise(2500, amplitude: 0.015);
      final resFan = AudioVadAnalyzer.analyzePcm16(fanHum);
      expect(resFan.hasSpeech, isFalse);
      expect(resFan.metrics.noiseFloorRms, greaterThan(0.0));
    });

    test('Rejects very short 200 ms sine tone burst as insufficient duration', () {
      final shortBurst = _sineTone(
        200,
        amplitude: 0.25,
        leadingSilenceMs: 500,
        trailingSilenceMs: 500,
      );
      final res = AudioVadAnalyzer.analyzePcm16(shortBurst);

      expect(res.hasSpeech, isFalse);
      expect(res.trimmedSamples, isNull);
      expect(res.metrics.speechDurationMs, lessThan(SttConstants.minSpeechDurationMs));
      expect(res.metrics.rejectionReason, equals('insufficient_speech_duration'));
    });

    test('Accepts 1.5 s sine tone burst and trims leading/trailing silence into valid WAV', () {
      final speechWithSilence = _sineTone(
        1500,
        amplitude: 0.20,
        leadingSilenceMs: 800,
        trailingSilenceMs: 800,
      );
      final res = AudioVadAnalyzer.analyzePcm16(speechWithSilence);

      expect(res.hasSpeech, isTrue);
      expect(res.metrics.speechDurationMs, greaterThanOrEqualTo(1400));
      expect(res.trimmedSamples, isNotNull);
      // Should strip most of the 1.6s of surrounding silence cleanly
      expect(res.trimmedSamples!.length, lessThan(speechWithSilence.length));
      expect(res.trimmedWavBytes, isNotNull);
      expect(res.trimmedWavBytes!.length, greaterThan(44));
      expect(String.fromCharCodes(res.trimmedWavBytes!.sublist(0, 4)), equals('RIFF'));
      expect(String.fromCharCodes(res.trimmedWavBytes!.sublist(8, 12)), equals('WAVE'));
    });

    test('LiveVadRecorderBuffer calibrates room floor across streamed chunks', () {
      final buffer = LiveVadRecorderBuffer(
        config: VadConfig.forRecognitionQuality(highSensitivity: false),
      );
      final samples = _sineTone(
        1000,
        amplitude: 0.18,
        leadingSilenceMs: 500,
        trailingSilenceMs: 400,
        noiseAmplitude: 0.008,
      );
      final bytes = _int16ToPcmBytes(samples);
      for (var i = 0; i < bytes.length; i += 640) {
        buffer.addChunk(
          Uint8List.sublistView(bytes, i, math.min(i + 640, bytes.length)),
        );
      }
      expect(buffer.hasDetectedSpeech, isTrue);
      final analyzed = buffer.finalizeAndAnalyze();
      expect(analyzed.hasSpeech, isTrue);
      expect(analyzed.metrics.noiseFloorRms, greaterThan(0.001));
    });

    test('Settings Voice Recognition Low vs Medium vs High maps to stricter vs balanced vs finer thresholds', () {
      final lowCfg = VadConfig.forRecognitionQuality(
        quality: VoiceRecognitionQuality.low,
      );
      final mediumCfg = VadConfig.forRecognitionQuality(
        quality: VoiceRecognitionQuality.medium,
      );
      final highCfg = VadConfig.forRecognitionQuality(
        quality: VoiceRecognitionQuality.high,
      );

      expect(lowCfg.minAbsRms, greaterThan(mediumCfg.minAbsRms));
      expect(mediumCfg.minAbsRms, greaterThan(highCfg.minAbsRms));
      expect(lowCfg.additiveMargin, greaterThan(mediumCfg.additiveMargin));
      expect(mediumCfg.additiveMargin, greaterThan(highCfg.additiveMargin));
      expect(lowCfg.multiplier, greaterThan(mediumCfg.multiplier));
      expect(mediumCfg.multiplier, greaterThan(highCfg.multiplier));
    });
  });

  group('Gate 2: TranscriptValidator Unit Tests', () {
    const weakVad = VadAudioMetrics(
      hasSpeech: false,
      totalDurationMs: 1500,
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

    const lowEnergyShortVad = VadAudioMetrics(
      hasSpeech: true,
      totalDurationMs: 900,
      speechDurationMs: 400,
      noiseFloorRms: 0.008,
      thresholdRms: 0.016,
      peakRms: 0.022,
      averageRms: 0.010,
      averageSpeechRms: 0.017,
      firstSpeechSampleIndex: 1600,
      lastSpeechSampleIndex: 8000,
    );

    const strongSpeechVad = VadAudioMetrics(
      hasSpeech: true,
      totalDurationMs: 1800,
      speechDurationMs: 1300,
      noiseFloorRms: 0.004,
      thresholdRms: 0.014,
      peakRms: 0.16,
      averageRms: 0.055,
      averageSpeechRms: 0.070,
      firstSpeechSampleIndex: 2000,
      lastSpeechSampleIndex: 22800,
    );

    test('Rejects "Thank you." on silent or weak audio, accepts on strong clear speech or full sentence', () {
      expect(
        TranscriptValidator.validate('Thank you.', vadMetrics: weakVad).isValid,
        isFalse,
      );
      expect(
        TranscriptValidator.validate('Thank you.', vadMetrics: lowEnergyShortVad).isValid,
        isFalse,
      );
      expect(
        TranscriptValidator.validate('Thank you.').isValid, // null VAD telemetry
        isFalse,
      );

      final strongRes = TranscriptValidator.validate(
        'Thank you.',
        vadMetrics: strongSpeechVad,
      );
      expect(strongRes.isValid, isTrue);
      expect(strongRes.cleanedText, equals('Thank you.'));

      // Real "Thank you" at the end of a full spoken answer must still pass
      final fullAnswer = TranscriptValidator.validate(
        'I led the SQLite migration last semester, thank you.',
        vadMetrics: lowEnergyShortVad,
      );
      expect(fullAnswer.isValid, isTrue);
      expect(
        fullAnswer.cleanedText,
        equals('I led the SQLite migration last semester, thank you.'),
      );
    });

    test('Rejects punctuation, blanks, bracketed tags, and phantom phrases', () {
      for (final phantom in const [
        '',
        '   ',
        '.',
        '...',
        '-',
        'a',
        '[BLANK_AUDIO]',
        '[silence]',
        '(silence)',
        '[music]',
        'you',
        'thanks for watching',
        'Thank you for watching.',
        'Please subscribe!',
        'Subtitles by Amara.org',
        'amara.org',
        '<|nospeech|>',
      ]) {
        expect(
          TranscriptValidator.validate(phantom, vadMetrics: strongSpeechVad).isValid,
          isFalse,
          reason: 'Expected phantom transcript "$phantom" to be rejected',
        );
      }
    });

    test('Accepts normal English sentence', () {
      final res = TranscriptValidator.validate(
        'I enjoy building reliable Flutter desktop apps.',
        vadMetrics: strongSpeechVad,
      );
      expect(res.isValid, isTrue);
      expect(
        res.cleanedText,
        equals('I enjoy building reliable Flutter desktop apps.'),
      );
    });

    test('Rejects repetitive word garbage and unreliable Whisper probabilities', () {
      expect(
        TranscriptValidator.validate(
          'you you you you',
          vadMetrics: strongSpeechVad,
        ).isValid,
        isFalse,
      );
      expect(
        TranscriptValidator.validate(
          'thank you thank you thank you',
          vadMetrics: strongSpeechVad,
        ).isValid,
        isFalse,
      );
      expect(
        TranscriptValidator.validate(
          'Good morning everyone',
          vadMetrics: strongSpeechVad,
          noSpeechProb: 0.85,
        ).isValid,
        isFalse,
      );
      expect(
        TranscriptValidator.validate(
          'Good morning everyone',
          vadMetrics: strongSpeechVad,
          avgLogProb: -1.5,
        ).isValid,
        isFalse,
      );
    });

    test('Rejects non-Latin script when session language is English, allows in Hinglish mode', () {
      const hindi = 'नमस्ते मेरा नाम आरव है';
      expect(
        TranscriptValidator.validate(
          hindi,
          vadMetrics: strongSpeechVad,
          expectLatinScript: true,
        ).isValid,
        isFalse,
      );
      expect(
        TranscriptValidator.validate(
          hindi,
          vadMetrics: strongSpeechVad,
          expectLatinScript: false,
        ).isValid,
        isTrue,
      );
    });
  });

  group('Real Recording Pipeline & Controller Gate 3 Integration Tests', () {
    late _CountingAiService ai;
    late TtsService tts;
    late SessionController sessionCtrl;

    setUp(() {
      Get.reset();
      ai = _CountingAiService();
      tts = TtsService()..initSync();
      sessionCtrl = SessionController();
      Get.put<AiService>(ai, permanent: true);
      Get.put<TtsService>(tts, permanent: true);
      Get.put<SessionController>(sessionCtrl, permanent: true);
    });

    tearDown(() async {
      await tts.stop();
      if (Get.isRegistered<InterviewSessionController>()) {
        Get.find<InterviewSessionController>().onClose();
      }
      Get.reset();
    });

    test('10 repeated silent/noisy recordings discard in Gate 1 without calling Whisper or submitting messages', () async {
      final fakeRecorder = _MockAudioRecorder();
      final stt = WhisperSttService(customRecorder: fakeRecorder);
      stt.isModelReady.value = true;
      Get.put<WhisperSttService>(stt, permanent: true);

      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      final initialMsgCount = ctrl.transcriptMessages.length;

      for (var attempt = 0; attempt < 10; attempt++) {
        // Alternate pure zero silence and background fan noise
        final noiseSamples = attempt.isEven
            ? _zeros(600)
            : _whiteNoise(600, amplitude: 0.005, seed: attempt + 1);
        fakeRecorder.nextPcmBytes = _int16ToPcmBytes(noiseSamples);

        final started = await stt.startRecording();
        expect(started, isTrue);
        // Wait > 300ms so rapid-tap cancel isn't the only reason; Gate 1 VAD discards it
        await Future<void>.delayed(const Duration(milliseconds: 350));

        ctrl.isListening.value = true;
        await ctrl.stopListeningAndTranscribe();

        expect(ctrl.isListening.value, isFalse);
        expect(ctrl.isTranscribing.value, isFalse);
        expect(stt.sttState.value, equals(SttState.idle));
        expect(ctrl.transcriptMessages.length, equals(initialMsgCount));
        expect(ai.streamCalls, equals(0));
        expect(tts.isPlaying.value, isFalse);
      }

      // Same 10-trial check even if simulated Whisper hallucinates "Thank you." on ambient noise
      final pipelineStt = _PipelineSttService(customRecorder: fakeRecorder);
      pipelineStt.simulatedRawWhisperOutput = 'Thank you.';
      for (var attempt = 0; attempt < 10; attempt++) {
        final noisySamples = _whiteNoise(3000, amplitude: 0.003, seed: 50 + attempt);
        final out = await pipelineStt.runFullGatePipelineFromAudio(
          pcmSamples: noisySamples,
        );
        expect(out, isNull);
      }
      expect(pipelineStt.whisperInvocations, equals(0));
    });

    test('Rapid mic tap (< 300 ms) cancels quietly before calling VAD/Whisper', () async {
      final fakeRecorder = _MockAudioRecorder();
      fakeRecorder.nextPcmBytes = _int16ToPcmBytes(_sineTone(200));
      final stt = WhisperSttService(customRecorder: fakeRecorder);
      stt.isModelReady.value = true;
      Get.put<WhisperSttService>(stt, permanent: true);

      expect(await stt.startRecording(), isTrue);
      // Stop after 50 ms (< 300 ms tap threshold)
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final out = await stt.stopAndTranscribe();

      expect(out, isNull);
      expect(stt.sttState.value, equals(SttState.idle));
      expect(stt.lastRejectionReason.value, equals('rapid_tap_cancelled'));
    });

    test('Controller submits once for real speech, deduplicates rapid duplicates, and rejects typed phantoms', () async {
      final stt = _PipelineSttService();
      stt.isModelReady.value = true;
      Get.put<WhisperSttService>(stt, permanent: true);

      final ctrl = Get.put(InterviewSessionController());
      addTearDown(ctrl.onClose);
      for (var i = 0; i < 40 && ctrl.isAiGenerating.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await tts.stop();

      final initialCount = ctrl.transcriptMessages.length;

      // Typed punctuation-only or single char rejected quietly by Gate 3 submitUserMessage
      await ctrl.submitUserMessage('...');
      await ctrl.submitUserMessage('a');
      expect(ctrl.transcriptMessages.length, equals(initialCount));
      expect(ai.streamCalls, equals(0));

      // Rapid toggling does not crash or duplicate messages
      for (var i = 0; i < 6; i++) {
        await ctrl.toggleListening();
      }
      await ctrl.toggleListening(false);
      expect(ctrl.isListening.value, isFalse);
      expect(ctrl.isTranscribing.value, isFalse);

      // Valid speech + rapid duplicate submit produces exactly 1 user turn and 1 AI call
      await ctrl.submitUserMessage(
        'I implemented indexed SQLite queries on Windows.',
        fromStt: true,
      );
      await ctrl.submitUserMessage(
        'I implemented indexed SQLite queries on Windows.',
        fromStt: true,
      );

      expect(ai.streamCalls, equals(1));
      expect(ctrl.transcriptMessages.length, equals(initialCount + 2));
      expect(
        ctrl.transcriptMessages[initialCount].text,
        equals('I implemented indexed SQLite queries on Windows.'),
      );
    });
  });
}
