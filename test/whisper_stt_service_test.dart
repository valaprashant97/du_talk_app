import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() {
    if (Get.isRegistered<WhisperSttService>()) {
      Get.find<WhisperSttService>().onClose();
    }
    if (Get.isRegistered<InterviewSessionController>()) {
      Get.find<InterviewSessionController>().onClose();
    }
    Get.reset();
  });

  group('WhisperLanguage Unit Tests', () {
    test('WhisperLanguage has auto detection and specific codes for Hindi, English, and Gujarati', () {
      expect(WhisperLanguage.values.length, equals(4));
      expect(WhisperLanguage.auto.code, equals('auto'));
      expect(WhisperLanguage.auto.isAuto, isTrue);
      expect(WhisperLanguage.english.code, equals('en'));
      expect(WhisperLanguage.hindi.code, equals('hi'));
      expect(WhisperLanguage.gujarati.code, equals('gu'));
    });

    test('WhisperLanguage fromCode parses valid and unknown codes correctly', () {
      expect(WhisperLanguage.fromCode('auto'), equals(WhisperLanguage.auto));
      expect(WhisperLanguage.fromCode('en'), equals(WhisperLanguage.english));
      expect(WhisperLanguage.fromCode('hi'), equals(WhisperLanguage.hindi));
      expect(WhisperLanguage.fromCode('gu'), equals(WhisperLanguage.gujarati));
      // Unknown fallback defaults to auto
      expect(WhisperLanguage.fromCode('fr'), equals(WhisperLanguage.auto));
      expect(WhisperLanguage.fromCode(''), equals(WhisperLanguage.auto));
    });

    test('WhisperLanguage labels and locales are correctly formatted', () {
      expect(WhisperLanguage.auto.label, equals('Auto Detect'));
      expect(WhisperLanguage.english.label, equals('English'));
      expect(WhisperLanguage.hindi.label, contains('Hindi'));
      expect(WhisperLanguage.gujarati.label, contains('Gujarati'));

      expect(WhisperLanguage.english.locale, equals('en-IN'));
      expect(WhisperLanguage.hindi.locale, equals('hi-IN'));
      expect(WhisperLanguage.gujarati.locale, equals('gu-IN'));
    });
  });

  group('SttState Unit Tests', () {
    test('SttState getters reflect busy states accurately', () {
      expect(SttState.idle.isBusy, isFalse);
      expect(SttState.idle.isRecording, isFalse);
      expect(SttState.idle.isTranscribing, isFalse);

      expect(SttState.recording.isBusy, isTrue);
      expect(SttState.recording.isRecording, isTrue);
      expect(SttState.recording.isTranscribing, isFalse);

      expect(SttState.transcribing.isBusy, isTrue);
      expect(SttState.transcribing.isRecording, isFalse);
      expect(SttState.transcribing.isTranscribing, isTrue);

      expect(SttState.success.isBusy, isFalse);
      expect(SttState.error.isBusy, isFalse);
    });
  });

  group('WhisperSttService Unit Tests', () {
    test('Initializes with default Whisper Base configuration and Auto Detect', () {
      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);

      expect(stt.selectedLanguage.value, equals(WhisperLanguage.auto));
      expect(stt.sttState.value, equals(SttState.idle));
      expect(stt.isDownloadingModel.value, isFalse);
      expect(stt.downloadProgress.value, equals(0.0));
      expect(stt.recordingDuration.value, equals(Duration.zero));

      expect(WhisperSttService.modelFileName, equals('ggml-base.bin'));
      expect(WhisperSttService.minValidModelSizeBytes, equals(100 * 1024 * 1024));
      expect(WhisperSttService.modelDownloadUrl, contains('ggml-base.bin'));
    });

    test('detectLanguage detects Hindi, Gujarati, and English accurately', () {
      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);

      // 1. Devanagari Hindi
      expect(
        stt.detectLanguage('नमस्ते, मेरा नाम राहुल है और मैं फ़्लटर डेवलपर हूँ।'),
        equals(WhisperLanguage.hindi),
      );

      // 2. Gujarati script
      expect(
        stt.detectLanguage('નમસ્તે, મારું નામ રોહન છે અને હું ડેવલપર છું.'),
        equals(WhisperLanguage.gujarati),
      );

      // 3. English
      expect(
        stt.detectLanguage('Hello, I am a Flutter mobile app developer.'),
        equals(WhisperLanguage.english),
      );

      // 4. Romanized / Hinglish keywords
      expect(
        stt.detectLanguage('namaste mera naam rahul hai'),
        equals(WhisperLanguage.hindi),
      );

      // 5. Romanized Gujarati keywords
      expect(
        stt.detectLanguage('kem cho maru naam harsh chhe'),
        equals(WhisperLanguage.gujarati),
      );

      // 6. Mixed technical interview words with Hindi script
      expect(
        stt.detectLanguage('Flutter में StatelessWidget और StatefulWidget के बीच क्या अंतर है?'),
        equals(WhisperLanguage.hindi),
      );

      // 7. Mixed technical interview words with Gujarati script
      expect(
        stt.detectLanguage('Flutter માં StatelessWidget અને StatefulWidget વચ્ચે શું તફાવત છે?'),
        equals(WhisperLanguage.gujarati),
      );

      // 8. Empty input defaults to English
      expect(stt.detectLanguage('   '), equals(WhisperLanguage.english));
    });

    test('Language mutator changes selected language reactively', () {
      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);

      stt.setLanguage(WhisperLanguage.hindi);
      expect(stt.selectedLanguage.value, equals(WhisperLanguage.hindi));

      stt.setLanguage(WhisperLanguage.gujarati);
      expect(stt.selectedLanguage.value, equals(WhisperLanguage.gujarati));

      stt.setLanguage(WhisperLanguage.english);
      expect(stt.selectedLanguage.value, equals(WhisperLanguage.english));

      stt.setLanguage(WhisperLanguage.auto);
      expect(stt.selectedLanguage.value, equals(WhisperLanguage.auto));
    });

    test('cancelDownload resets downloading state', () {
      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);

      stt.isDownloadingModel.value = true;
      stt.cancelDownload();

      expect(stt.isDownloadingModel.value, isFalse);
      expect(stt.statusMessage.value, equals('Download cancelled'));
    });
  });

  group('InterviewSessionController with Whisper STT Integration', () {
    test('Controller handles STT state changes and message addition', () {
      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);

      final controller = InterviewSessionController();
      Get.put<InterviewSessionController>(controller);

      expect(controller.stt, isNotNull);
      expect(controller.isListening.value, isFalse);
      expect(controller.isTranscribing.value, isFalse);
      expect(controller.transcriptMessages.length, greaterThanOrEqualTo(2));

      // Test adding transcript message
      final countBefore = controller.transcriptMessages.length;
      controller.transcriptMessages.add(
        const TranscriptMessage(
          id: 'test-1',
          isAi: false,
          senderName: 'Candidate',
          text: 'This is an offline test response.',
          timestamp: '10:30 AM',
        ),
      );

      expect(controller.transcriptMessages.length, equals(countBefore + 1));
      expect(controller.transcriptMessages.last.text, equals('This is an offline test response.'));
    });

    test('Controller setSttLanguage updates WhisperSttService language', () {
      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);

      final controller = InterviewSessionController();
      Get.put<InterviewSessionController>(controller);

      controller.setSttLanguage(WhisperLanguage.hindi);
      expect(stt.selectedLanguage.value, equals(WhisperLanguage.hindi));

      controller.setSttLanguage(WhisperLanguage.gujarati);
      expect(stt.selectedLanguage.value, equals(WhisperLanguage.gujarati));
    });
  });
}
