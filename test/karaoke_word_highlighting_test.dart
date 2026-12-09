import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/colors/app_colors.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/core/utils/karaoke_word_mapper.dart';
import 'package:du_talk_app/app/modules/interview_session/widgets/interview_main_panel.dart';
import 'package:du_talk_app/app/services/tts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() async {
    if (Get.isRegistered<TtsService>()) {
      await Get.find<TtsService>().stop();
    }
    Get.reset();
  });

  group('KaraokeWordMapper', () {
    test('preserves all punctuation, spaces, and formatting exactly', () {
      const sample = 'Good morning! How are you today?\n  Let\'s start.';
      final mapper = KaraokeWordMapper(sample);

      expect(mapper.segments.map((s) => s.text).join(), sample);
      expect(mapper.wordCount, 8);
      expect(
        mapper.segments
            .where((s) => s.isWord)
            .map((s) => s.text)
            .toList(),
        ['Good', 'morning', 'How', 'are', 'you', 'today', "Let's", 'start'],
      );
    });

    test('maps sequential word progress callbacks and handles TTS expansions', () {
      const display = 'DuTalk AI says: Good morning!';
      final mapper = KaraokeWordMapper(display);

      int idx = -1;
      // "DuTalk" -> "Du" + "Talk"
      idx = mapper.resolveNextWordIndex(
        currentWordIndex: idx,
        speechText: 'Du Talk A I says: Good morning!',
        start: 0,
        end: 2,
        word: 'Du',
      );
      expect(idx, 0);

      idx = mapper.resolveNextWordIndex(
        currentWordIndex: idx,
        speechText: 'Du Talk A I says: Good morning!',
        start: 3,
        end: 7,
        word: 'Talk',
      );
      expect(idx, 0);

      // "AI" -> "A" + "I"
      idx = mapper.resolveNextWordIndex(
        currentWordIndex: idx,
        speechText: 'Du Talk A I says: Good morning!',
        start: 8,
        end: 9,
        word: 'A',
      );
      expect(idx, 1);

      idx = mapper.resolveNextWordIndex(
        currentWordIndex: idx,
        speechText: 'Du Talk A I says: Good morning!',
        start: 10,
        end: 11,
        word: 'I',
      );
      expect(idx, 1);

      idx = mapper.resolveNextWordIndex(
        currentWordIndex: idx,
        speechText: 'Du Talk A I says: Good morning!',
        start: 12,
        end: 16,
        word: 'says',
      );
      expect(idx, 2);

      idx = mapper.resolveNextWordIndex(
        currentWordIndex: idx,
        speechText: 'Du Talk A I says: Good morning!',
        start: 18,
        end: 22,
        word: 'Good',
      );
      expect(idx, 3);

      idx = mapper.resolveNextWordIndex(
        currentWordIndex: idx,
        speechText: 'Du Talk A I says: Good morning!',
        start: 23,
        end: 30,
        word: 'morning',
      );
      expect(idx, 4);
    });
  });

  group('InterviewMainPanel Karaoke Highlighting (Obx + TextSpan)', () {
    testWidgets(
      'highlights only current word and keeps previously spoken words green',
      (WidgetTester tester) async {
        const sentence = 'Good morning! How are you today?';
        final tts = Get.put<TtsService>(TtsService()..initSync());

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: InterviewMainPanel(
                questionText: sentence,
                questionUtteranceId: 'utt_1',
                isLoadingQuestion: false,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Start speaking
        await tts.speak(
          sentence,
          displayText: sentence,
          utteranceId: 'utt_1',
        );
        await tester.pump();

        // Simulate word 0: "Good"
        tts.handleSpeechProgressForTest(
          text: sentence,
          start: 0,
          end: 4,
          word: 'Good',
        );
        await tester.pump();

        Text richWidget = tester.widget<Text>(
          find.byKey(const ValueKey<String>('question_text_content')),
        );
        expect(richWidget.textSpan!.toPlainText(), sentence);

        List<TextSpan> spans =
            (richWidget.textSpan! as TextSpan).children!.cast<TextSpan>();

        // "Good" is currently highlighted (white text + green background)
        final goodSpan1 = spans.firstWhere((s) => s.text == 'Good');
        expect(goodSpan1.style?.backgroundColor, isNotNull);
        expect(goodSpan1.style?.color, Colors.white);

        // "morning" is not yet spoken (default darkTextPrimary, no background)
        final morningSpan1 = spans.firstWhere((s) => s.text == 'morning');
        expect(morningSpan1.style?.backgroundColor, isNull);
        expect(morningSpan1.style?.color, AppColors.darkTextPrimary);

        // Simulate word 1: "morning"
        tts.handleSpeechProgressForTest(
          text: sentence,
          start: 5,
          end: 12,
          word: 'morning',
        );
        await tester.pump();

        richWidget = tester.widget<Text>(
          find.byKey(const ValueKey<String>('question_text_content')),
        );
        spans = (richWidget.textSpan! as TextSpan).children!.cast<TextSpan>();

        // "Good" remains green without background highlight
        final goodSpan2 = spans.firstWhere((s) => s.text == 'Good');
        expect(goodSpan2.style?.backgroundColor, isNull);
        expect(goodSpan2.style?.color, AppColors.successDark);

        // "morning" is now the single highlighted word
        final morningSpan2 = spans.firstWhere((s) => s.text == 'morning');
        expect(morningSpan2.style?.backgroundColor, isNotNull);
        expect(morningSpan2.style?.color, Colors.white);

        // "How" is still upcoming
        final howSpan2 = spans.firstWhere((s) => s.text == 'How');
        expect(howSpan2.style?.backgroundColor, isNull);
        expect(howSpan2.style?.color, AppColors.darkTextPrimary);

        // Complete utterance naturally -> all words remain green, no active highlight
        tts.completeUtteranceForTest(naturalCompletion: true);
        await tester.pump();

        richWidget = tester.widget<Text>(
          find.byKey(const ValueKey<String>('question_text_content')),
        );
        spans = (richWidget.textSpan! as TextSpan).children!.cast<TextSpan>();

        for (final word in ['Good', 'morning', 'How', 'are', 'you', 'today']) {
          final span = spans.firstWhere((s) => s.text == word);
          expect(span.style?.color, AppColors.successDark);
          expect(span.style?.backgroundColor, isNull);
        }
      },
    );
  });
}
