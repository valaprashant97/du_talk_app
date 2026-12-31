import '../data/enums/practice_enums.dart';

/// Definition of a single evaluation metric and its maximum marks.
class EvaluationMetricDefinition {
  final String name;
  final int maxMarks;
  final String guideline;

  const EvaluationMetricDefinition({
    required this.name,
    required this.maxMarks,
    required this.guideline,
  });
}

/// Centralized configuration for text-based AI evaluation metrics and weights.
class EvaluationConfig {
  EvaluationConfig._();

  static const int totalMaxMarks = 100;

  /// Exact 7 metrics for Mock Interview (sum = 100).
  static const List<EvaluationMetricDefinition> mockInterviewMetrics = [
    EvaluationMetricDefinition(
      name: 'Response Relevance',
      maxMarks: 15,
      guideline: 'How directly the user answers the interview questions.',
    ),
    EvaluationMetricDefinition(
      name: 'Answer Quality',
      maxMarks: 20,
      guideline: 'Accuracy, completeness, depth, and usefulness of answers.',
    ),
    EvaluationMetricDefinition(
      name: 'Subject Knowledge',
      maxMarks: 20,
      guideline: 'Understanding of relevant technical or professional concepts.',
    ),
    EvaluationMetricDefinition(
      name: 'Problem-Solving Skills',
      maxMarks: 15,
      guideline: 'Logical reasoning, analytical thinking, and solution approaches.',
    ),
    EvaluationMetricDefinition(
      name: 'Answer Structure',
      maxMarks: 10,
      guideline: 'Organization, clarity, and logical flow of answers.',
    ),
    EvaluationMetricDefinition(
      name: 'Communication Skills',
      maxMarks: 10,
      guideline: 'Clarity, readability, and effectiveness of written communication.',
    ),
    EvaluationMetricDefinition(
      name: 'Professionalism',
      maxMarks: 10,
      guideline: 'Professional language, appropriate responses, and workplace communication.',
    ),
  ];

  /// Exact 6 metrics for English Conversation (sum = 100).
  static const List<EvaluationMetricDefinition> englishConversationMetrics = [
    EvaluationMetricDefinition(
      name: 'Grammar',
      maxMarks: 20,
      guideline: 'Correct grammatical usage.',
    ),
    EvaluationMetricDefinition(
      name: 'Sentence Formation',
      maxMarks: 20,
      guideline: 'Sentence construction, word order, and sentence completeness.',
    ),
    EvaluationMetricDefinition(
      name: 'Vocabulary',
      maxMarks: 15,
      guideline: 'Word selection, variety, and appropriate usage.',
    ),
    EvaluationMetricDefinition(
      name: 'Conversation Skills',
      maxMarks: 20,
      guideline: 'Ability to maintain meaningful and contextually appropriate conversations.',
    ),
    EvaluationMetricDefinition(
      name: 'Comprehension',
      maxMarks: 15,
      guideline: 'Understanding questions, instructions, and previous messages.',
    ),
    EvaluationMetricDefinition(
      name: 'Response Relevance',
      maxMarks: 10,
      guideline: 'Ability to provide appropriate and contextually relevant answers.',
    ),
  ];

  /// Returns the ordered metric definitions for [module].
  static List<EvaluationMetricDefinition> metricsForModule(
    PracticeModule module,
  ) {
    return module == PracticeModule.mockInterview
        ? mockInterviewMetrics
        : englishConversationMetrics;
  }

  /// Returns the ordered metric names for [module].
  static List<String> metricNamesForModule(PracticeModule module) {
    return metricsForModule(module).map((m) => m.name).toList(growable: false);
  }

  /// Returns the maximum marks for [metricTitle] in [module].
  /// Returns 0 if [metricTitle] is not part of [module].
  static int maxMarksFor(PracticeModule module, String metricTitle) {
    final normalized = metricTitle.trim().toLowerCase();
    for (final def in metricsForModule(module)) {
      if (def.name.toLowerCase() == normalized) {
        return def.maxMarks;
      }
    }
    return 0;
  }

  /// Resolves the maximum marks for [metricTitle] when module is known or inferred.
  static int resolveMaxMarks(String metricTitle, {PracticeModule? module}) {
    if (module != null) {
      final exact = maxMarksFor(module, metricTitle);
      if (exact > 0) return exact;
    }
    final normalized = metricTitle.trim().toLowerCase();
    for (final def in mockInterviewMetrics) {
      if (def.name.toLowerCase() == normalized) return def.maxMarks;
    }
    for (final def in englishConversationMetrics) {
      if (def.name.toLowerCase() == normalized) return def.maxMarks;
    }
    return 100;
  }

  /// Returns true if [titles] exactly match the canonical metric names for [module].
  static bool matchesModuleMetrics(
    PracticeModule module,
    Iterable<String> titles,
  ) {
    final expected = metricNamesForModule(module);
    final actual = titles.map((t) => t.trim()).toList();
    if (actual.length != expected.length) return false;
    for (var i = 0; i < expected.length; i++) {
      if (actual[i].toLowerCase() != expected[i].toLowerCase()) {
        return false;
      }
    }
    return true;
  }

  /// Computes a qualitative status label from [score] out of [maxMarks].
  static String statusForScore(int score, int maxMarks) {
    if (maxMarks <= 0 || score <= 0) return 'Insufficient Evidence';
    final ratio = score / maxMarks;
    if (ratio >= 0.85) return 'Excellent';
    if (ratio >= 0.70) return 'Strong';
    if (ratio >= 0.50) return 'Good';
    return 'Needs Improvement';
  }

  /// Computes an overall grade label from a total score out of 100.
  static String gradeForTotalScore(int totalScore) {
    if (totalScore <= 0) return 'Insufficient Data';
    if (totalScore >= 90) return 'Outstanding (A+)';
    if (totalScore >= 80) return 'Excellent (A)';
    if (totalScore >= 75) return 'Very Good (B+)';
    if (totalScore >= 70) return 'Good (B)';
    if (totalScore >= 60) return 'Average (C)';
    if (totalScore >= 50) return 'Below Average (D)';
    if (totalScore >= 40) return 'Poor (E)';
    return 'Fail (F)';
  }
}
