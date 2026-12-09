import 'package:flutter_test/flutter_test.dart';
import 'package:du_talk_app/app/core/utils/text_sanitizer.dart';
import 'package:du_talk_app/app/core/utils/tts_text_cleaner.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';

void main() {
  group('TextSanitizer Unit Tests', () {
    test('Sanitizes exact screenshot style failures (tone cues, filler openers, markdown, emojis, placeholders)', () {
      const rawScreenshotReply =
          '**(Warmly and professionally)** 😊 Okay, here we go! '
          'Welcome to [Company Name], [Candidate Name]! '
          '"**Tell me about yourself** and your Flutter experience? *smiles*"';

      final clean = TextSanitizer.sanitize(rawScreenshotReply);

      expect(clean, isNot(contains('**')));
      expect(clean, isNot(contains('*')));
      expect(clean, isNot(contains('😊')));
      expect(clean, isNot(contains('[Company Name]')));
      expect(clean, isNot(contains('[Candidate Name]')));
      expect(clean, isNot(contains('[')));
      expect(clean, isNot(contains(']')));
      expect(clean.toLowerCase(), isNot(contains('warmly')));
      expect(clean.toLowerCase(), isNot(contains('here we go')));
      expect(clean.toLowerCase(), isNot(contains('smiles')));
      expect(clean, contains('Tell me about yourself and your Flutter experience?'));
    });

    test('Strips heavy emojis including ZWJ sequences, flags, skin-tone modifiers, and variation selectors', () {
      const emojiHeavy =
          'Great answer! 👍🏽👨‍💻🇮🇳🇺🇸🚀✨🎉 '
          'Can you walk me through how you debug memory leaks in Flutter? 🔥💡';

      final clean = TextSanitizer.sanitize(emojiHeavy);

      expect(clean, 'Great answer! Can you walk me through how you debug memory leaks in Flutter?');
    });

    test('Strips markdown headings, bullets, blockquotes, inline code, links (keeping anchor text), and tables', () {
      const markdownText = '''
# Interview Turn
> Remember to breathe.
- Good clarity on state management.
1. You explained `GetX` well.
Check the [official docs](https://flutter.dev) if needed.
| Skill | Rating |
| --- | --- |
| Dart | Strong |
What challenge did you face with GetX?
''';

      final clean = TextSanitizer.sanitize(
        markdownText,
        enforceSentenceLimit: false,
      );

      expect(clean, isNot(contains('#')));
      expect(clean, isNot(contains('`')));
      expect(clean, isNot(contains('https://flutter.dev')));
      expect(clean, isNot(contains('|')));
      expect(clean, contains('official docs'));
      expect(clean, contains('What challenge did you face with GetX?'));
    });

    test('Strips nested brackets, braces, angle tags, and stage parentheticals completely', () {
      const nested =
          '*(nodding warmly)* (in a friendly [cheerful] tone) '
          '[[Insert greeting]] {{company_name}} <candidate_name> '
          'I see your point (especially about caching). Why did you choose SQLite?';

      final clean = TextSanitizer.sanitize(nested);

      expect(clean, isNot(contains('[')));
      expect(clean, isNot(contains(']')));
      expect(clean, isNot(contains('{')));
      expect(clean, isNot(contains('}')));
      expect(clean, isNot(contains('<')));
      expect(clean, isNot(contains('>')));
      expect(clean, isNot(contains('nodding')));
      expect(clean, isNot(contains('friendly')));
      // Normal parenthetical content that is not a stage cue is preserved gently
      expect(clean, contains('I see your point'));
      expect(clean, contains('especially about caching'));
      expect(clean, contains('Why did you choose SQLite?'));
    });

    test('Preserves Devanagari Hindi letters and vowel matras in mixed Hindi/English input while stripping emojis', () {
      const mixedHindiEnglish = 'नमस्ते, मैं Flutter developer हूँ 👍 and I love building apps.';
      final clean = TextSanitizer.sanitizeUserInput(mixedHindiEnglish);

      expect(clean, contains('नमस्ते'));
      expect(clean, contains('हूँ'));
      expect(clean, contains('Flutter developer'));
      expect(clean, isNot(contains('👍')));
    });

    test('Preserves already-clean natural conversational reply verbatim', () {
      const cleanReply = 'Good point. How did you handle offline caching in that project?';
      final result = TextSanitizer.sanitize(cleanReply);

      expect(result, equals(cleanReply));
    });

    test('Truncates replies longer than 3 sentences while preserving the question sentence', () {
      const tooLong =
          'That sounds very interesting. '
          'I appreciate the detail about SQLite. '
          'State management is indeed tricky in desktop apps. '
          'Microservices also bring extra latency. '
          'How did you test database migrations before release?';

      final result = TextSanitizer.sanitize(tooLong);
      final sentences = TextSanitizer.splitSentences(result);

      expect(sentences.length, lessThanOrEqualTo(2));
      expect(
        result,
        contains('How did you test database migrations before release?'),
      );
    });

    test('hasPlaceholderPattern detects unresolved template tokens accurately', () {
      expect(TextSanitizer.hasPlaceholderPattern('Hello [Candidate Name]!'), isTrue);
      expect(TextSanitizer.hasPlaceholderPattern('Welcome to {{company}}.'), isTrue);
      expect(TextSanitizer.hasPlaceholderPattern('Hi {role} candidate'), isTrue);
      expect(TextSanitizer.hasPlaceholderPattern('<think>internal thought</think>Hello there.'), isFalse);
      expect(TextSanitizer.hasPlaceholderPattern('Hello Priya, tell me about yourself.'), isFalse);
    });
  });

  group('StreamingTextSanitizer Incremental Buffering Tests', () {
    test('Buffers partial markdown, think tags, and brackets before emitting clean completed sentences', () {
      final streamSanitizer = StreamingTextSanitizer();

      expect(streamSanitizer.addChunk('<think>plan question'), isEmpty);
      expect(streamSanitizer.addChunk('</think>**(Warmly)** Good '), isEmpty);
      expect(streamSanitizer.addChunk('point! 😊 '), hasLength(1));
      expect(streamSanitizer.emittedSentences.first, equals('Good point!'));

      // Partial bracket should hold back sentence emission until closed
      expect(streamSanitizer.addChunk('Tell [Company'), isEmpty);
      expect(streamSanitizer.addChunk(' Name] more about GetX? '), hasLength(1));
      expect(streamSanitizer.detectedPlaceholder, isTrue);

      final done = streamSanitizer.finish();
      expect(done.fullSanitizedText, isNot(contains('*')));
      expect(done.fullSanitizedText, isNot(contains('[')));
      expect(done.fullSanitizedText, isNot(contains('😊')));
      expect(done.fullSanitizedText, contains('Good point!'));
      expect(done.fullSanitizedText, contains('more about GetX?'));

      // Verify emitted sentences and finished text never diverge even if >3 sentences streamed
      final multiStream = StreamingTextSanitizer();
      final streamedOut = <String>[];
      streamedOut.addAll(multiStream.addChunk('First sentence. '));
      streamedOut.addAll(multiStream.addChunk('Second sentence. '));
      streamedOut.addAll(multiStream.addChunk('Third sentence? '));
      streamedOut.addAll(multiStream.addChunk('Fourth extra sentence.'));
      final multiDone = multiStream.finish();
      final combinedSpoken = [...streamedOut, ...multiDone.finalSentences].join(' ');
      expect(multiDone.fullSanitizedText, equals(combinedSpoken));
    });
  });

  group('TtsTextCleaner Speech Normalization Tests', () {
    test('Expands symbols cleanly and strips URLs, markdown, and all emojis before TTS', () {
      const rawForSpeech =
          '**(Cheerfully)** 🚀 You got 85% & scored 4/5 on read/write APIs in C++! '
          'Read [Flutter guide](https://docs.flutter.dev) or visit www.example.com 👍🏽';

      final spoken = TtsTextCleaner.clean(rawForSpeech);

      expect(spoken, isNot(contains('%')));
      expect(spoken, isNot(contains('&')));
      expect(spoken, isNot(contains('/')));
      expect(spoken, isNot(contains('https://')));
      expect(spoken, isNot(contains('www.')));
      expect(spoken, isNot(contains('🚀')));
      expect(spoken, isNot(contains('👍')));
      expect(spoken, isNot(contains('*')));
      expect(spoken, contains('85 percent'));
      expect(spoken, contains('and'));
      expect(spoken, contains('4 out of 5'));
      expect(spoken, contains('read or write'));
      expect(spoken, contains('C plus plus'));
      expect(spoken, contains('Flutter guide'));
    });
  });

  group('WhisperSttService Transcript Cleaning Tests', () {
    test('Filters empty output and Whisper hallucination tags cleanly', () {
      expect(WhisperSttService.cleanAndValidateTranscript(''), isNull);
      expect(WhisperSttService.cleanAndValidateTranscript('   '), isNull);
      expect(WhisperSttService.cleanAndValidateTranscript('[BLANK_AUDIO]'), isNull);
      expect(WhisperSttService.cleanAndValidateTranscript('(silence)'), isNull);
      expect(WhisperSttService.cleanAndValidateTranscript('(inaudible)'), isNull);
      expect(WhisperSttService.cleanAndValidateTranscript('<|nospeech|>'), isNull);
      expect(WhisperSttService.cleanAndValidateTranscript('👍👍'), isNull);

      expect(
        WhisperSttService.cleanAndValidateTranscript('[BLANK_AUDIO] I enjoy Dart and Flutter 👍'),
        equals('I enjoy Dart and Flutter'),
      );
    });
  });
}
