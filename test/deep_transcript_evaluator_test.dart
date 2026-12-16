import 'package:flutter_test/flutter_test.dart';
import 'package:du_talk_app/app/ai/agents/evaluation_report_parser.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/services/evaluation_config.dart';
import 'package:du_talk_app/app/services/transcript_evaluator.dart';

void main() {
  group('EvaluationConfig Exact Weights & Metrics', () {
    test('Mock Interview has exact 7 metrics summing to 100', () {
      const expected = {
        'Response Relevance': 15,
        'Answer Quality': 20,
        'Subject Knowledge': 20,
        'Problem-Solving Skills': 15,
        'Answer Structure': 10,
        'Communication Skills': 10,
        'Professionalism': 10,
      };
      final defs = EvaluationConfig.mockInterviewMetrics;
      expect(defs.length, equals(7));
      final total = defs.fold<int>(0, (sum, m) => sum + m.maxMarks);
      expect(total, equals(100));
      for (final def in defs) {
        expect(expected[def.name], equals(def.maxMarks));
      }
    });

    test('English Conversation has exact 6 metrics summing to 100', () {
      const expected = {
        'Grammar': 20,
        'Sentence Formation': 20,
        'Vocabulary': 15,
        'Conversation Skills': 20,
        'Comprehension': 15,
        'Response Relevance': 10,
      };
      final defs = EvaluationConfig.englishConversationMetrics;
      expect(defs.length, equals(6));
      final total = defs.fold<int>(0, (sum, m) => sum + m.maxMarks);
      expect(total, equals(100));
      for (final def in defs) {
        expect(expected[def.name], equals(def.maxMarks));
      }
    });
  });

  group('TranscriptEvaluator Text-Only Evaluation Tests', () {
    test('Empty or AI-only conversation returns 0/100 and Insufficient Data', () {
      final messages = [
        const TranscriptMessage(
          id: 'q1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Hello! Tell me about your experience with distributed systems and caching.',
          timestamp: '10:00 AM',
        ),
      ];

      final result = TranscriptEvaluator.evaluate(
        transcriptHistory: messages,
        module: PracticeModule.mockInterview,
        role: 'Backend Engineer',
      );

      expect(result.overallScore, equals(0));
      expect(result.overallGrade, equals('Insufficient Data'));
      expect(result.metrics.length, equals(7));
      expect(result.insufficientEvidenceMetrics.length, equals(7));
      for (final m in result.metrics) {
        expect(m.score, equals(0));
        expect(m.status, equals('Insufficient Evidence'));
      }
    });

    test('Accurately detects subject-verb agreement errors in Grammar metric', () {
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
      expect(grammarMetric.maxScore, equals(20));
      expect(grammarMetric.score, lessThan(16));
      expect(
        result.areasToImprove.any((a) => a.toLowerCase().contains('grammar')),
        isTrue,
      );
      expect(
        result.overallScore,
        equals(result.metrics.fold<int>(0, (s, m) => s + m.score)),
      );
    });

    test('Evaluates Mock Interview with exact weights and sum == overallScore', () {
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
              'Firstly, I advocate for Clean Architecture with strict separation of domain, data, and presentation layers. '
              'Because we isolate business logic, we can optimize testability and handle edge cases cleanly.',
          timestamp: '10:01 AM',
        ),
        const TranscriptMessage(
          id: 'q2',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'How do you debug performance bottlenecks in production?',
          timestamp: '10:02 AM',
        ),
        const TranscriptMessage(
          id: 'a2',
          isAi: false,
          senderName: 'You',
          text:
              'We measure frame latency and profile rebuilds, then cache immutable responses to eliminate unnecessary work.',
          timestamp: '10:03 AM',
        ),
      ];

      final result = TranscriptEvaluator.evaluate(
        transcriptHistory: messages,
        module: PracticeModule.mockInterview,
        role: 'Senior Flutter Developer',
        technicalSkills: ['Flutter', 'Dart', 'Clean Architecture'],
      );

      expect(result.metrics.length, equals(7));
      for (final m in result.metrics) {
        expect(m.score, inInclusiveRange(0, m.maxScore));
      }
      expect(
        result.overallScore,
        equals(result.metrics.fold<int>(0, (s, m) => s + m.score)),
      );
      expect(result.keyStrengths, isNotEmpty);
      expect(result.areasToImprove, isNotEmpty);
      expect(result.improvementTips, isNotEmpty);
    });
  });

  group('EvaluationReportParser Validation & Dart Score Calculation', () {
    test('Calculates overallScore in Dart from metric marks and clamps out-of-range marks', () {
      const rawJson = '''
```json
{
  "overall_score": 999,
  "summary": "Clear answers with minor grammar slips.",
  "metrics": {
    "Grammar": 17,
    "Sentence Formation": 15,
    "Vocabulary": 12,
    "Conversation Skills": 16,
    "Comprehension": 13,
    "Response Relevance": 25,
    "Extra Invalid Metric": 50
  },
  "key_strengths": ["Responds directly to questions."],
  "areas_to_improve": ["Watch article usage."],
  "important_tips": ["Write 2-3 complete sentences per turn."]
}
```
''';

      final history = [
        const TranscriptMessage(
          id: 'q1',
          isAi: true,
          senderName: 'AI Partner',
          text: 'What did you do this weekend?',
          timestamp: '10:00 AM',
        ),
        const TranscriptMessage(
          id: 'u1',
          isAi: false,
          senderName: 'You',
          text: 'I visited my family and cooked dinner together.',
          timestamp: '10:01 AM',
        ),
      ];

      final result = EvaluationReportParser.parse(
        rawJson,
        PracticeModule.englishConversation,
        textSummary: TranscriptEvaluator.summarizeTranscript(history),
        transcriptHistory: history,
      );

      expect(result, isNotNull);
      expect(result!.metrics.length, equals(6));
      expect(
        result.metrics.any((m) => m.title == 'Extra Invalid Metric'),
        isFalse,
      );
      final relevance =
          result.metrics.firstWhere((m) => m.title == 'Response Relevance');
      // Clamped to maxMarks = 10
      expect(relevance.score, equals(10));
      // 17 + 15 + 12 + 16 + 13 + 10 = 83
      expect(result.overallScore, equals(83));
    });

    test('Returns null on malformed JSON or missing metrics', () {
      final history = [
        const TranscriptMessage(
          id: 'u1',
          isAi: false,
          senderName: 'You',
          text: 'Hello there, how are you?',
          timestamp: '10:01 AM',
        ),
      ];
      final summary = TranscriptEvaluator.summarizeTranscript(history);

      expect(
        EvaluationReportParser.parse(
          'not valid json at all',
          PracticeModule.englishConversation,
          textSummary: summary,
        ),
        isNull,
      );

      expect(
        EvaluationReportParser.parse(
          '{"summary": "Missing metrics object"}',
          PracticeModule.mockInterview,
          textSummary: summary,
        ),
        isNull,
      );
    });
  });
}
