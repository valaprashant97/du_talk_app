import 'dart:math' as math;
import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import '../modules/review_feedback/controllers/review_feedback_controller.dart';
import 'evaluation_config.dart';

/// Text-only summary of a completed conversation transcript.
class TranscriptTextSummary {
  final int userTurnCount;
  final int aiTurnCount;
  final int totalUserWords;
  final double avgWordsPerTurn;
  final int minWordsPerTurn;
  final int maxWordsPerTurn;
  final int uniqueWordsCount;
  final double lexicalDiversity;
  final String weakestAnswer;
  final String strongestAnswer;

  const TranscriptTextSummary({
    required this.userTurnCount,
    required this.aiTurnCount,
    required this.totalUserWords,
    required this.avgWordsPerTurn,
    required this.minWordsPerTurn,
    required this.maxWordsPerTurn,
    required this.uniqueWordsCount,
    required this.lexicalDiversity,
    required this.weakestAnswer,
    required this.strongestAnswer,
  });

  bool get hasInsufficientEvidence => userTurnCount == 0 || totalUserWords < 3;
}

class SkillAssessmentItem {
  final String skill;
  final bool assessed;
  final int? score;
  final String note;

  const SkillAssessmentItem({
    required this.skill,
    required this.assessed,
    this.score,
    required this.note,
  });
}

class WeakAnswerUpgrade {
  final String weakPoint;
  final String betterVersion;

  const WeakAnswerUpgrade({
    required this.weakPoint,
    required this.betterVersion,
  });
}

class SessionEvaluationResult {
  final int overallScore;
  final String overallGrade;
  final String summary;
  final List<FeedbackMetric> metrics;
  final List<String> keyStrengths;
  final List<String> areasToImprove;
  final List<String> improvementTips;
  final List<String> insufficientEvidenceMetrics;
  final String? improvedSampleAnswer;
  final List<String> nextSteps;
  final List<SkillAssessmentItem> skillAssessments;
  final List<String> strongAnswers;
  final List<WeakAnswerUpgrade> weakAnswerUpgrades;

  const SessionEvaluationResult({
    required this.overallScore,
    required this.overallGrade,
    required this.summary,
    required this.metrics,
    required this.keyStrengths,
    required this.areasToImprove,
    required this.improvementTips,
    this.insufficientEvidenceMetrics = const [],
    this.improvedSampleAnswer,
    this.nextSteps = const [],
    this.skillAssessments = const [],
    this.strongAnswers = const [],
    this.weakAnswerUpgrades = const [],
  });
}

/// Text-based transcript analyzer and deterministic offline fallback evaluator.
///
/// Only evaluates user-authored text turns while using AI turns strictly as
/// conversational context (questions asked, topic continuity).
class TranscriptEvaluator {
  TranscriptEvaluator._();

  static const Set<String> _stopWords = {
    'a', 'an', 'the', 'is', 'are', 'was', 'were', 'be', 'been', 'being',
    'have', 'has', 'had', 'do', 'does', 'did', 'will', 'would', 'could',
    'should', 'may', 'might', 'can', 'to', 'of', 'in', 'for', 'on', 'with',
    'at', 'by', 'from', 'as', 'into', 'through', 'during', 'before', 'after',
    'and', 'but', 'or', 'nor', 'so', 'yet', 'both', 'either', 'neither',
    'not', 'no', 'yes', 'i', 'me', 'my', 'we', 'our', 'you', 'your', 'he',
    'she', 'it', 'its', 'they', 'their', 'this', 'that', 'these', 'those',
    'what', 'which', 'who', 'whom', 'how', 'when', 'where', 'why', 'if',
    'then', 'than', 'also', 'just', 'very', 'really', 'about', 'there',
  };

  static const Set<String> _structureConnectives = {
    'first', 'firstly', 'second', 'secondly', 'finally', 'because',
    'therefore', 'however', 'moreover', 'additionally', 'for example',
    'for instance', 'in summary', 'consequently', 'as a result', 'specifically',
    'initially', 'eventually', 'meanwhile', 'overall',
  };

  static const Set<String> _reasoningMarkers = {
    'because', 'since', 'therefore', 'tradeoff', 'trade-off', 'approach',
    'solution', 'analyze', 'analysis', 'debug', 'measure', 'metric',
    'optimize', 'design', 'architecture', 'scale', 'latency', 'cache',
    'testing', 'edge case', 'root cause', 'bottleneck', 'alternative',
  };

  static FeedbackMetric emptyMetric(
    String title,
    int maxScore, [
    String status = 'Insufficient Evidence',
  ]) {
    return FeedbackMetric(
      title: title,
      score: 0,
      maxScore: maxScore,
      icon: FeedbackMetric.iconForTitle(title),
      status: status,
    );
  }

  static List<FeedbackMetric> buildEmptyMetrics(
    PracticeModule module, {
    String status = 'Insufficient Evidence',
  }) {
    return EvaluationConfig.metricsForModule(module)
        .map((def) => emptyMetric(def.name, def.maxMarks, status))
        .toList(growable: false);
  }

  static TranscriptTextSummary summarizeTranscript(
    List<TranscriptMessage> transcriptHistory,
  ) {
    final userTurns = transcriptHistory
        .where((m) => !m.isAi && m.text.trim().isNotEmpty)
        .toList();
    final aiTurns = transcriptHistory
        .where((m) => m.isAi && m.text.trim().isNotEmpty)
        .toList();

    if (userTurns.isEmpty) {
      return const TranscriptTextSummary(
        userTurnCount: 0,
        aiTurnCount: 0,
        totalUserWords: 0,
        avgWordsPerTurn: 0,
        minWordsPerTurn: 0,
        maxWordsPerTurn: 0,
        uniqueWordsCount: 0,
        lexicalDiversity: 0,
        weakestAnswer: '',
        strongestAnswer: '',
      );
    }

    final wordCounts = <int>[];
    final uniqueWords = <String>{};
    String weakest = userTurns.first.text.trim();
    String strongest = userTurns.first.text.trim();
    var minWords = 1 << 20;
    var maxWords = -1;
    var totalWords = 0;

    for (final turn in userTurns) {
      final text = turn.text.trim();
      final words = _tokenizeWords(text);
      final count = words.length;
      wordCounts.add(count);
      totalWords += count;
      uniqueWords.addAll(words);

      if (count < minWords) {
        minWords = count;
        weakest = text;
      }
      if (count > maxWords) {
        maxWords = count;
        strongest = text;
      }
    }

    final diversity = totalWords > 0 ? uniqueWords.length / totalWords : 0.0;
    return TranscriptTextSummary(
      userTurnCount: userTurns.length,
      aiTurnCount: aiTurns.length,
      totalUserWords: totalWords,
      avgWordsPerTurn: totalWords / userTurns.length,
      minWordsPerTurn: minWords == (1 << 20) ? 0 : minWords,
      maxWordsPerTurn: maxWords < 0 ? 0 : maxWords,
      uniqueWordsCount: uniqueWords.length,
      lexicalDiversity: diversity,
      weakestAnswer: weakest,
      strongestAnswer: strongest,
    );
  }

  /// Deterministic text-only fallback evaluation when AI evaluation is offline
  /// or unavailable. Never invents marks without transcript evidence.
  static SessionEvaluationResult evaluate({
    required List<TranscriptMessage> transcriptHistory,
    required PracticeModule module,
    String? role,
    String? topic,
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
    InterviewType? interviewType,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
    String? targetCompany,
    String? education,
  }) {
    final summary = summarizeTranscript(transcriptHistory);
    final defs = EvaluationConfig.metricsForModule(module);

    if (summary.hasInsufficientEvidence) {
      return SessionEvaluationResult(
        overallScore: 0,
        overallGrade: 'Insufficient Data',
        summary: module == PracticeModule.mockInterview
            ? 'Insufficient conversation data to evaluate. No substantive candidate responses were recorded.'
            : 'Insufficient conversation data to evaluate. No substantive user responses were recorded.',
        metrics: buildEmptyMetrics(module, status: 'Insufficient Evidence'),
        insufficientEvidenceMetrics:
            defs.map((d) => d.name).toList(growable: false),
        keyStrengths: const [
          'Not enough user responses were recorded to identify clear strengths.',
        ],
        areasToImprove: const [
          'Provide complete text responses to the AI prompts so each metric can be evaluated.',
        ],
        improvementTips: const [
          'Answer each question with at least 2 to 3 complete sentences explaining your reasoning.',
        ],
      );
    }

    final userTurns = transcriptHistory
        .where((m) => !m.isAi && m.text.trim().isNotEmpty)
        .toList();
    final qaPairs = _extractQuestionAnswerPairs(transcriptHistory);
    final relevanceRatio = _computeQuestionRelevanceRatio(qaPairs);
    final grammarIssues = _detectGrammarIssues(userTurns);
    final sentenceMetrics = _analyzeSentences(userTurns);
    final connectiveCount = _countMatches(userTurns, _structureConnectives);
    final reasoningCount = _countMatches(userTurns, _reasoningMarkers);
    final professionalismScoreRatio = _computeProfessionalismRatio(userTurns);
    final subjectHits = _computeSubjectKnowledgeRatio(
      userTurns,
      technicalSkills: technicalSkills,
      role: role,
    );

    final evidenceFactor =
        (summary.userTurnCount / 3.0).clamp(0.35, 1.0) *
        (summary.avgWordsPerTurn / 18.0).clamp(0.45, 1.0);
    final insufficientMetrics = <String>[];

    double ratioForMetric(String name) {
      switch (name) {
        case 'Response Relevance':
          return (0.45 + 0.55 * relevanceRatio) *
              (qaPairs.isEmpty ? 0.65 : 1.0) *
              (0.6 + 0.4 * evidenceFactor);
        case 'Answer Quality':
          final depth = (summary.avgWordsPerTurn / 32.0).clamp(0.25, 1.0);
          return (0.40 * depth + 0.35 * relevanceRatio + 0.25 * math.min(1.0, reasoningCount / 3.0)) *
              (0.65 + 0.35 * evidenceFactor);
        case 'Subject Knowledge':
          if (summary.totalUserWords < 15) {
            insufficientMetrics.add(name);
            return 0.25;
          }
          return (0.45 + 0.55 * subjectHits) * (0.65 + 0.35 * evidenceFactor);
        case 'Problem-Solving Skills':
          if (reasoningCount == 0 && summary.totalUserWords < 20) {
            insufficientMetrics.add(name);
            return 0.25;
          }
          final reasonRatio = math.min(1.0, reasoningCount / math.max(2.0, userTurns.length.toDouble()));
          return (0.38 + 0.62 * reasonRatio) * (0.65 + 0.35 * evidenceFactor);
        case 'Answer Structure':
          final connRatio = math.min(1.0, connectiveCount / math.max(2.0, userTurns.length.toDouble()));
          return (0.40 + 0.35 * sentenceMetrics.completenessRatio + 0.25 * connRatio) *
              (0.7 + 0.3 * evidenceFactor);
        case 'Communication Skills':
          final clarity = (1.0 - (grammarIssues.length / math.max(4.0, userTurns.length * 2.0))).clamp(0.25, 1.0);
          return (0.45 * sentenceMetrics.completenessRatio + 0.55 * clarity) *
              (0.7 + 0.3 * evidenceFactor);
        case 'Professionalism':
          return professionalismScoreRatio * (0.7 + 0.3 * evidenceFactor);
        case 'Grammar':
          final penalty = (grammarIssues.length * 0.14).clamp(0.0, 0.70);
          return (0.90 - penalty) * (0.7 + 0.3 * evidenceFactor);
        case 'Sentence Formation':
          return (0.35 + 0.65 * sentenceMetrics.completenessRatio) *
              (0.7 + 0.3 * evidenceFactor);
        case 'Vocabulary':
          final lex = (summary.lexicalDiversity / 0.72).clamp(0.30, 1.0);
          return (0.35 + 0.65 * lex) * (0.65 + 0.35 * evidenceFactor);
        case 'Conversation Skills':
          final turnRatio = (summary.userTurnCount / 4.0).clamp(0.30, 1.0);
          return (0.45 * turnRatio + 0.55 * relevanceRatio) *
              (0.7 + 0.3 * evidenceFactor);
        case 'Comprehension':
          return (0.40 + 0.60 * relevanceRatio) *
              (qaPairs.isEmpty ? 0.65 : 1.0) *
              (0.65 + 0.35 * evidenceFactor);
        default:
          return 0.5;
      }
    }

    final metrics = <FeedbackMetric>[];
    for (final def in defs) {
      final ratio = ratioForMetric(def.name).clamp(0.0, 1.0);
      final score = (ratio * def.maxMarks).round().clamp(0, def.maxMarks);
      final status = insufficientMetrics.contains(def.name)
          ? 'Insufficient Evidence'
          : EvaluationConfig.statusForScore(score, def.maxMarks);
      metrics.add(
        FeedbackMetric(
          title: def.name,
          score: score,
          maxScore: def.maxMarks,
          icon: FeedbackMetric.iconForTitle(def.name),
          status: status,
        ),
      );
    }

    final overallScore = metrics.fold<int>(0, (sum, m) => sum + m.score);
    final overallGrade = EvaluationConfig.gradeForTotalScore(overallScore);

    final strengths = _buildStrengths(
      module: module,
      metrics: metrics,
      summary: summary,
      relevanceRatio: relevanceRatio,
      connectiveCount: connectiveCount,
      grammarIssues: grammarIssues,
    );
    final improvements = _buildImprovements(
      module: module,
      metrics: metrics,
      summary: summary,
      grammarIssues: grammarIssues,
      insufficientMetrics: insufficientMetrics,
    );
    final tips = _buildTips(
      module: module,
      metrics: metrics,
      grammarIssues: grammarIssues,
      summary: summary,
    );

    final modeLabel = module == PracticeModule.mockInterview
        ? 'mock interview'
        : 'English conversation';
    final evalSummary =
        'Evaluated ${summary.userTurnCount} user responses (${summary.totalUserWords} words) in this $modeLabel, earning $overallScore/100 ($overallGrade).';

    return SessionEvaluationResult(
      overallScore: overallScore,
      overallGrade: overallGrade,
      summary: evalSummary,
      metrics: metrics,
      keyStrengths: strengths,
      areasToImprove: improvements,
      improvementTips: tips,
      insufficientEvidenceMetrics: insufficientMetrics,
    );
  }

  static List<String> _tokenizeWords(String text) {
    return RegExp(r"[a-zA-Z0-9']+")
        .allMatches(text.toLowerCase())
        .map((m) => m.group(0)!)
        .where((w) => w.isNotEmpty)
        .toList();
  }

  static List<({String question, String answer})> _extractQuestionAnswerPairs(
    List<TranscriptMessage> history,
  ) {
    final pairs = <({String question, String answer})>[];
    String? lastAi;
    for (final msg in history) {
      final text = msg.text.trim();
      if (text.isEmpty) continue;
      if (msg.isAi) {
        lastAi = text;
      } else if (lastAi != null) {
        pairs.add((question: lastAi, answer: text));
      }
    }
    return pairs;
  }

  static double _computeQuestionRelevanceRatio(
    List<({String question, String answer})> pairs,
  ) {
    if (pairs.isEmpty) return 0.65;
    var totalScore = 0.0;
    for (final pair in pairs) {
      final qTokens = _tokenizeWords(pair.question)
          .where((w) => w.length > 3 && !_stopWords.contains(w))
          .toSet();
      final aTokens = _tokenizeWords(pair.answer)
          .where((w) => w.length > 3 && !_stopWords.contains(w))
          .toSet();
      final answerLenFactor = (aTokens.length / 6.0).clamp(0.2, 1.0);
      if (qTokens.isEmpty) {
        totalScore += answerLenFactor;
        continue;
      }
      final overlap = qTokens.intersection(aTokens).length;
      final overlapRatio = (overlap / math.min(4, qTokens.length)).clamp(0.0, 1.0);
      totalScore += (0.55 * answerLenFactor + 0.45 * overlapRatio).clamp(0.0, 1.0);
    }
    return (totalScore / pairs.length).clamp(0.0, 1.0);
  }

  static List<String> _detectGrammarIssues(List<TranscriptMessage> userTurns) {
    final issues = <String>[];
    final patterns = <({RegExp regex, String label})>[
      (
        regex: RegExp(r'\b(he|she|it)\s+(are|were|have|do)\b', caseSensitive: false),
        label: 'Subject-verb agreement (e.g. he/she/it with plural verb)',
      ),
      (
        regex: RegExp(r'\b(i|you|we|they)\s+(is|was|has)\b', caseSensitive: false),
        label: 'Subject-verb agreement (e.g. I/you/we/they with singular verb)',
      ),
      (
        regex: RegExp(r'\byesterday\b[^.!?]*\b(go|come|eat|see|make|take|do)\b', caseSensitive: false),
        label: 'Past-tense verb mismatch with time marker',
      ),
      (
        regex: RegExp(r'\b(a)\s+[aeiou][a-z]+\b', caseSensitive: false),
        label: 'Article usage ("a" before vowel sound)',
      ),
      (
        regex: RegExp(r'\bdid\s+\w+(ed)\b', caseSensitive: false),
        label: 'Double past marking after "did"',
      ),
    ];

    for (final turn in userTurns) {
      for (final p in patterns) {
        if (p.regex.hasMatch(turn.text)) {
          issues.add(p.label);
        }
      }
    }
    return issues.toSet().toList();
  }

  static ({double completenessRatio, double avgSentenceWords}) _analyzeSentences(
    List<TranscriptMessage> userTurns,
  ) {
    var totalSentences = 0;
    var completeSentences = 0;
    var totalWords = 0;

    for (final turn in userTurns) {
      final parts = turn.text
          .split(RegExp(r'[.!?]+'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (parts.isEmpty) continue;
      for (final s in parts) {
        totalSentences++;
        final words = _tokenizeWords(s);
        totalWords += words.length;
        if (words.length >= 4) {
          completeSentences++;
        }
      }
    }

    if (totalSentences == 0) {
      return (completenessRatio: 0.3, avgSentenceWords: 0.0);
    }
    return (
      completenessRatio: (completeSentences / totalSentences).clamp(0.0, 1.0),
      avgSentenceWords: totalWords / totalSentences,
    );
  }

  static int _countMatches(
    List<TranscriptMessage> userTurns,
    Set<String> terms,
  ) {
    var count = 0;
    for (final turn in userTurns) {
      final lower = turn.text.toLowerCase();
      for (final term in terms) {
        if (lower.contains(term)) count++;
      }
    }
    return count;
  }

  static double _computeProfessionalismRatio(List<TranscriptMessage> userTurns) {
    final combined = userTurns.map((t) => t.text.toLowerCase()).join(' ');
    final unprofessional = RegExp(r'\b(whatever|dunno|idk|bruh|lol|wtf|stupid|crap)\b');
    if (unprofessional.hasMatch(combined)) return 0.45;
    if (combined.contains('thank') ||
        combined.contains('please') ||
        combined.contains('experience') ||
        combined.contains('team')) {
      return 0.88;
    }
    return 0.78;
  }

  static double _computeSubjectKnowledgeRatio(
    List<TranscriptMessage> userTurns, {
    required List<String> technicalSkills,
    String? role,
  }) {
    final combined = userTurns.map((t) => t.text.toLowerCase()).join(' ');
    final targets = <String>[
      ...technicalSkills.map((s) => s.toLowerCase()),
      if (role != null)
        ..._tokenizeWords(role).where((w) => w.length > 3 && !_stopWords.contains(w)),
    ];
    if (targets.isEmpty) {
      return ( _countMatches(userTurns, _reasoningMarkers) / 4.0 ).clamp(0.45, 0.90);
    }
    var hits = 0;
    for (final target in targets) {
      if (combined.contains(target)) hits++;
    }
    return (0.40 + 0.60 * (hits / math.min(4, targets.length))).clamp(0.0, 1.0);
  }

  static List<String> _buildStrengths({
    required PracticeModule module,
    required List<FeedbackMetric> metrics,
    required TranscriptTextSummary summary,
    required double relevanceRatio,
    required int connectiveCount,
    required List<String> grammarIssues,
  }) {
    final strengths = <String>[];
    final sorted = [...metrics]
      ..sort((a, b) => (b.score / math.max(1, b.maxScore))
          .compareTo(a.score / math.max(1, a.maxScore)));

    for (final m in sorted.take(3)) {
      final ratio = m.maxScore > 0 ? m.score / m.maxScore : 0.0;
      if (ratio >= 0.70) {
        strengths.add(
          'Strong ${m.title} (${m.score}/${m.maxScore}) demonstrated across ${summary.userTurnCount} responses.',
        );
      }
    }
    if (relevanceRatio >= 0.65) {
      strengths.add(
        'Maintains direct relevance to the AI prompts throughout the conversation.',
      );
    }
    if (connectiveCount >= 2) {
      strengths.add(
        'Uses structured transition words to organize ideas clearly.',
      );
    }
    if (grammarIssues.isEmpty && summary.totalUserWords >= 15) {
      strengths.add(
        'Consistent grammatical accuracy across ${summary.totalUserWords} words written.',
      );
    }
    if (strengths.isEmpty) {
      strengths.add(
        'Participated in ${summary.userTurnCount} conversation turns with ${summary.totalUserWords} total words.',
      );
    }
    return strengths;
  }

  static List<String> _buildImprovements({
    required PracticeModule module,
    required List<FeedbackMetric> metrics,
    required TranscriptTextSummary summary,
    required List<String> grammarIssues,
    required List<String> insufficientMetrics,
  }) {
    final improvements = <String>[];
    for (final m in insufficientMetrics) {
      improvements.add(
        'Insufficient transcript evidence to thoroughly evaluate $m.',
      );
    }
    for (final issue in grammarIssues.take(2)) {
      improvements.add('Recurring grammar pattern observed: $issue.');
    }
    final sortedLow = [...metrics]
      ..sort((a, b) => (a.score / math.max(1, a.maxScore))
          .compareTo(b.score / math.max(1, b.maxScore)));
    for (final m in sortedLow.take(2)) {
      final ratio = m.maxScore > 0 ? m.score / m.maxScore : 0.0;
      if (ratio < 0.70 && !insufficientMetrics.contains(m.title)) {
        improvements.add(
          '${m.title} scored ${m.score}/${m.maxScore}; responses could include greater depth and specificity.',
        );
      }
    }
    if (summary.avgWordsPerTurn < 12) {
      improvements.add(
        'Average response length (${summary.avgWordsPerTurn.round()} words) is brief, limiting detailed evaluation.',
      );
    }
    if (improvements.isEmpty) {
      improvements.add(
        'Continue expanding answers with concrete examples to push scores closer to full marks.',
      );
    }
    return improvements;
  }

  static List<String> _buildTips({
    required PracticeModule module,
    required List<FeedbackMetric> metrics,
    required List<String> grammarIssues,
    required TranscriptTextSummary summary,
  }) {
    final tips = <String>[];
    final sortedLow = [...metrics]
      ..sort((a, b) => (a.score / math.max(1, a.maxScore))
          .compareTo(b.score / math.max(1, b.maxScore)));

    for (final m in sortedLow.take(2)) {
      if (module == PracticeModule.mockInterview) {
        tips.add(
          'To improve ${m.title}, structure your response with a direct answer, concrete technical detail, and measurable outcome.',
        );
      } else {
        tips.add(
          'To strengthen ${m.title}, write 2 to 3 complete sentences per turn using clear connecting phrases.',
        );
      }
    }
    if (grammarIssues.isNotEmpty) {
      tips.add(
        'Review subject-verb agreement and verb tense consistency before sending each response.',
      );
    }
    if (summary.avgWordsPerTurn < 15) {
      tips.add(
        'Aim for 20+ words per response with specific examples so your strengths are clearly demonstrated.',
      );
    }
    return tips;
  }
}
