import 'package:flutter_test/flutter_test.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/services/transcript_evaluator.dart';

void main() {
  group('TranscriptEvaluator Deep Accuracy & Measurable Performance Tests', () {
    test('Accurately detects and penalizes filler words with exact counts in feedback', () {
      final messages = [
        const TranscriptMessage(
          id: 'q1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Can you tell me about your project background?',
          timestamp: '10:00 AM',
        ),
        const TranscriptMessage(
          id: 'a1',
          isAi: false,
          senderName: 'You',
          text:
              'Like, um, basically I worked on this app, you know, and like, it was honestly kind of difficult.',
          timestamp: '10:01 AM',
        ),
      ];

      final result = TranscriptEvaluator.evaluate(
        transcriptHistory: messages,
        module: PracticeModule.englishConversation,
        topic: 'Project Experience',
      );

      // Filler words detected: 'like' (2), 'um' (1), 'basically' (1), 'you know' (1), 'kind of' (1), 'honestly' (1)
      final fillerMetric = result.metrics.firstWhere((m) => m.title == 'Filler Word Control');
      expect(fillerMetric.score, lessThanOrEqualTo(75));

      // Verifies that areasToImprove cites actual detected filler words
      final hasFillerFeedback = result.areasToImprove.any((area) =>
          area.contains('Filler') && (area.contains('like') || area.contains('um')));
      expect(hasFillerFeedback, isTrue);
    });

    test('Accurately detects subject-verb agreement errors and cites them', () {
      final messages = [
        const TranscriptMessage(
          id: 'q1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'How does your team collaborate?',
          timestamp: '10:00 AM',
        ),
        const TranscriptMessage(
          id: 'a1',
          isAi: false,
          senderName: 'You',
          text:
              'He do not agree with our decisions, and they was working on separate tasks without communication.',
          timestamp: '10:01 AM',
        ),
      ];

      final result = TranscriptEvaluator.evaluate(
        transcriptHistory: messages,
        module: PracticeModule.englishConversation,
        topic: 'Teamwork',
      );

      final grammarMetric = result.metrics.firstWhere((m) => m.title == 'Grammar');
      expect(grammarMetric.score, lessThan(85));

      // Areas to improve must cite the grammatical discrepancy
      final hasGrammarFeedback = result.areasToImprove.any((area) =>
          area.toLowerCase().contains('grammar') || area.toLowerCase().contains('subject-verb'));
      expect(hasGrammarFeedback, isTrue);
    });

    test('Rewards advanced technical vocabulary and Clean Architecture concepts with evidence', () {
      final messages = [
        const TranscriptMessage(
          id: 'q1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'What architectural patterns do you employ in complex Flutter applications?',
          timestamp: '10:00 AM',
        ),
        const TranscriptMessage(
          id: 'a1',
          isAi: false,
          senderName: 'You',
          text:
              'I advocate for Clean Architecture with strict separation of domain, data, and presentation layers. We enforce testability, modularity, and return functional Either or Result objects for robust error handling without unhandled exceptions.',
          timestamp: '10:01 AM',
        ),
      ];

      final result = TranscriptEvaluator.evaluate(
        transcriptHistory: messages,
        module: PracticeModule.mockInterview,
        role: 'Senior Flutter Developer',
        technicalSkills: ['Flutter', 'Dart', 'Clean Architecture', 'BLoC'],
      );

      final techMetric = result.metrics.firstWhere((m) => m.title == 'Technical Knowledge');
      expect(techMetric.score, greaterThanOrEqualTo(88));
      expect(techMetric.status, anyOf(equals('Strong'), equals('Excellent')));

      // Strengths must cite actual technical concepts mentioned
      final hasTechStrengths = result.keyStrengths.any((s) =>
          s.contains('Clean Architecture') ||
          s.contains('domain') ||
          s.contains('technical') ||
          s.contains('engineering'));
      expect(hasTechStrengths, isTrue);
    });

    test('Evaluates STAR framework structure and provides evidence-based suggestions', () {
      final messagesWithStar = [
        const TranscriptMessage(
          id: 'q1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Tell me about a time you handled an urgent release deadline.',
          timestamp: '10:00 AM',
        ),
        const TranscriptMessage(
          id: 'a1',
          isAi: false,
          senderName: 'You',
          text:
              'During our capstone project, our mentor asked for a major authentication feature just four days before release. Firstly, I analyzed the architecture and divided the requirements into milestones. Secondly, I implemented the OAuth token refresh logic and collaborated closely with the backend engineer. As a result, we delivered the feature on schedule with zero security regressions.',
          timestamp: '10:01 AM',
        ),
      ];

      final resultWithStar = TranscriptEvaluator.evaluate(
        transcriptHistory: messagesWithStar,
        module: PracticeModule.mockInterview,
        role: 'Full Stack Engineer',
      );

      final structMetric = resultWithStar.metrics.firstWhere((m) => m.title == 'Answer Structure');
      expect(structMetric.score, greaterThanOrEqualTo(85));
      expect(resultWithStar.overallGrade, anyOf(equals('Ready for Next Round'), equals('Good Potential')));

      // Key strengths must highlight structural delivery
      final hasStructureStrength = resultWithStar.keyStrengths.any((s) =>
          s.toLowerCase().contains('structur') || s.toLowerCase().contains('framing'));
      expect(hasStructureStrength, isTrue);
    });

    test('Detects repetitive crutch words and generates targeted vocabulary recommendations', () {
      final messages = [
        const TranscriptMessage(
          id: 'q1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'How was your study session today?',
          timestamp: '10:00 AM',
        ),
        const TranscriptMessage(
          id: 'a1',
          isAi: false,
          senderName: 'You',
          text:
              'It was a very nice day and I had a very good study session with very interesting books and very helpful notes.',
          timestamp: '10:01 AM',
        ),
      ];

      final result = TranscriptEvaluator.evaluate(
        transcriptHistory: messages,
        module: PracticeModule.englishConversation,
        topic: 'Daily Life',
      );

      // Areas to improve should notice repetitive phrasing
      final hasRepetitionNote = result.areasToImprove.any((area) =>
          area.toLowerCase().contains('repetit') ||
          area.toLowerCase().contains('variety') ||
          area.toLowerCase().contains('synonym'));
      expect(hasRepetitionNote, isTrue);
    });
  });
}
