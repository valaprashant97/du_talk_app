import 'dart:math' as math;
import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import '../modules/review_feedback/controllers/review_feedback_controller.dart';

class SpeakingMetricsSummary {
  final double wordsPerMinute;
  final int fillerCount;
  final int answerCount;
  final double avgAnswerWords;
  final int minAnswerWords;
  final int maxAnswerWords;
  final String weakestAnswer;

  const SpeakingMetricsSummary({
    required this.wordsPerMinute,
    required this.fillerCount,
    required this.answerCount,
    required this.avgAnswerWords,
    required this.minAnswerWords,
    required this.maxAnswerWords,
    required this.weakestAnswer,
  });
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
    this.improvedSampleAnswer,
    this.nextSteps = const [],
    this.skillAssessments = const [],
    this.strongAnswers = const [],
    this.weakAnswerUpgrades = const [],
  });
}

/// Linguistic analysis evidence extracted from real conversation transcripts.
class _LinguisticEvidence {
  final int totalWords;
  final double avgWordsPerAnswer;
  final int uniqueWordsCount;
  final double lexicalDiversity;
  final List<String> advancedWordsFound;
  final Map<String, int> fillerCounts;
  final int totalFillerCount;
  final double fillerRatio;
  final List<String> structuralConnectives;
  final int totalStructureCount;
  final List<String> grammarIssues;
  final double avgSentenceLength;
  final double sentenceLengthVariance;
  final List<String> complexConjunctions;
  final List<String> hedgePhrases;
  final List<String> assertivePhrases;
  final Map<String, int> repeatedCrutches;
  final double questionRelevanceRatio;
  final int techKeywordHits;
  final List<String> techKeywordsFound;
  final int starElementsCount;
  final List<String> keyTopicAnchors;

  const _LinguisticEvidence({
    required this.totalWords,
    required this.avgWordsPerAnswer,
    required this.uniqueWordsCount,
    required this.lexicalDiversity,
    required this.advancedWordsFound,
    required this.fillerCounts,
    required this.totalFillerCount,
    required this.fillerRatio,
    required this.structuralConnectives,
    required this.totalStructureCount,
    required this.grammarIssues,
    required this.avgSentenceLength,
    required this.sentenceLengthVariance,
    required this.complexConjunctions,
    required this.hedgePhrases,
    required this.assertivePhrases,
    required this.repeatedCrutches,
    required this.questionRelevanceRatio,
    required this.techKeywordHits,
    required this.techKeywordsFound,
    required this.starElementsCount,
    required this.keyTopicAnchors,
  });
}

/// High-accuracy, deterministic NLP evaluator that deeply analyzes conversation transcripts.
/// Grounded strictly in actual student answers, word counts, syntactic grammar rules,
/// lexical sophistication, structural connectives, hedge/assertive phrasing, repeated crutches,
/// and prompt-answer semantic relevance.
class TranscriptEvaluator {
  TranscriptEvaluator._();

  static const List<String> _fillerWords = [
    'um', 'uh', 'er', 'ah', 'like', 'actually', 'basically', 'literally',
    'honestly', 'you know', 'kind of', 'sort of', 'i mean', 'so yeah',
    'you see', 'at the end of the day',
  ];

  static const List<String> _structuralConnectives = [
    'firstly', 'secondly', 'thirdly', 'finally', 'subsequently', 'furthermore',
    'moreover', 'in addition', 'specifically', 'for example', 'for instance',
    'as a result', 'consequently', 'therefore', 'on the other hand', 'however',
    'in contrast', 'whereas', 'while', 'nevertheless', 'in conclusion', 'to summarize',
  ];

  static const List<String> _complexConjunctions = [
    'although', 'whereas', 'while', 'since', 'because', 'unless', 'even though',
    'furthermore', 'moreover', 'however', 'consequently', 'therefore', 'as a result',
  ];

  static const List<String> _hedgePhrases = [
    'i guess', 'maybe', 'probably', "i'm not sure", "i don't really know",
    'sort of', 'kind of', 'perhaps', 'i think maybe', 'hopefully',
  ];

  static const List<String> _assertivePhrases = [
    'definitely', 'specifically', 'advocate', 'ensure', 'ensured', 'achieved',
    'implemented', 'resolved', 'prioritize', 'prioritized', 'strongly believe',
    'in my experience', 'confident', 'confidently',
  ];

  static const List<String> _advancedVocabulary = [
    'architecture', 'architectural', 'scalable', 'scalability', 'maintainable',
    'maintainability', 'optimization', 'efficiency', 'clean', 'domain', 'modular',
    'modularity', 'testability', 'asynchronous', 'concurrency', 'resilient',
    'resilience', 'latency', 'throughput', 'cluster', 'replication', 'partitioned',
    'idempotent', 'idempotency', 'decoupling', 'circuit breaker', 'middleware',
    'abstraction', 'encapsulation', 'polymorphism', 'functional', 'sealed',
    'benchmark', 'benchmarking', 'milestone', 'refactor', 'refactored', 'telemetry',
    'observability', 'failover', 'orchestration', 'microservice', 'microservices',
    'pipeline', 'distributed', 'regression', 'regressions', 'vulnerability',
    'vulnerabilities', 'mitigate', 'mitigation', 'comprehensive', 'methodology',
    'framework', 'collaborate', 'collaboratively', 'deliverable', 'deliverables',
    'stakeholder', 'stakeholders', 'initiative', 'objective', 'prioritize',
    'prioritization', 'perspectives', 'decompress', 'adaptability', 'diligent',
    'trajectory', 'substantive', 'blessing in disguise', 'bite the bullet',
    'spontaneous', 'expressive', 'inflection', 'nuance', 'pros and cons',
    'unwind', 'balance', 'rewarding', 'enthusiastic', 'articulate', 'contextual',
  ];

  static const List<String> _stopWords = [
    'a', 'an', 'the', 'and', 'or', 'but', 'is', 'are', 'was', 'were', 'to',
    'of', 'in', 'on', 'at', 'by', 'for', 'with', 'about', 'as', 'into',
    'like', 'through', 'after', 'over', 'between', 'out', 'against', 'during',
    'without', 'before', 'under', 'around', 'among', 'that', 'this', 'these',
    'those', 'it', 'its', 'he', 'she', 'they', 'we', 'i', 'you', 'what',
    'how', 'why', 'when', 'where', 'which', 'who', 'whom', 'can', 'could',
    'will', 'would', 'should', 'do', 'does', 'did', 'have', 'has', 'had',
  ];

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
    final userMessages = transcriptHistory.where((m) => !m.isAi).toList();
    final aiMessages = transcriptHistory.where((m) => m.isAi).toList();

    // Handle incomplete sessions
    if (userMessages.isEmpty) {
      return SessionEvaluationResult(
        overallScore: 0,
        overallGrade: 'Incomplete Session',
        summary:
            'No student responses were recorded during this session. Practice answering questions to receive an evidence-based evaluation.',
        metrics: module == PracticeModule.mockInterview
            ? _emptyInterviewMetrics()
            : _emptyEnglishMetrics(),
        keyStrengths: const [
          'Session setup initiated and audio/text channel established.'
        ],
        areasToImprove: const [
          'No candidate answers were provided to evaluate.',
          'Speak or type your responses during the practice questions.',
        ],
        improvementTips: const [
          'Take your time to answer each question thoroughly.',
          'Aim to provide 2 to 3 substantive sentences per question.',
        ],
      );
    }

    final evidence = _extractLinguisticEvidence(
      userMessages: userMessages,
      aiMessages: aiMessages,
      role: role,
      topic: topic,
      technicalSkills: technicalSkills,
    );

    if (module == PracticeModule.mockInterview) {
      return _evaluateMockInterview(
        evidence: evidence,
        role: role ?? 'Software Engineer',
        difficulty: difficulty,
        technicalSkills: technicalSkills,
        softSkills: softSkills,
        targetCompany: targetCompany,
      );
    } else {
      return _evaluateEnglishConversation(
        evidence: evidence,
        topic: topic ?? 'Daily Life',
        difficulty: difficulty,
      );
    }
  }

  /// Extracts deep linguistic and behavioral evidence from transcript turns.
  static _LinguisticEvidence _extractLinguisticEvidence({
    required List<TranscriptMessage> userMessages,
    required List<TranscriptMessage> aiMessages,
    String? role,
    String? topic,
    List<String> technicalSkills = const [],
  }) {
    final fullUserText = userMessages.map((m) => m.text).join(' ');
    final lowerUserText = fullUserText.toLowerCase();

    // Word tokenization
    final words = lowerUserText
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();

    final totalWords = words.length;
    final avgWordsPerAnswer = totalWords / math.max(1, userMessages.length);
    final uniqueWords = words.toSet();
    final lexicalDiversity = words.isNotEmpty
        ? (uniqueWords.length / words.length).clamp(0.2, 1.0)
        : 0.5;

    // Sentence analysis
    final sentenceSplits = fullUserText
        .split(RegExp(r'[.!?]+|\n+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final sentenceWordCounts = sentenceSplits.map((s) {
      return s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    }).toList();

    final avgSentenceLength = sentenceWordCounts.isNotEmpty
        ? sentenceWordCounts.reduce((a, b) => a + b) / sentenceWordCounts.length
        : 12.0;

    double sentenceVariance = 0.0;
    if (sentenceWordCounts.length > 1) {
      final sumSq = sentenceWordCounts
          .map((c) => math.pow(c - avgSentenceLength, 2))
          .reduce((a, b) => a + b);
      sentenceVariance = math.sqrt(sumSq / sentenceWordCounts.length);
    }

    // Filler word detection with counts
    final fillerCounts = <String, int>{};
    int totalFillerCount = 0;
    for (final filler in _fillerWords) {
      final count = RegExp(r'\b' + RegExp.escape(filler) + r'\b',
              caseSensitive: false)
          .allMatches(fullUserText)
          .length;
      if (count > 0) {
        fillerCounts[filler] = count;
        totalFillerCount += count;
      }
    }
    final fillerRatio = totalWords > 0
        ? (totalFillerCount / totalWords).clamp(0.0, 0.4)
        : 0.0;

    // Structural connectives detection
    final structuralFound = <String>[];
    for (final connective in _structuralConnectives) {
      if (RegExp(r'\b' + RegExp.escape(connective) + r'\b',
              caseSensitive: false)
          .hasMatch(fullUserText)) {
        structuralFound.add(connective);
      }
    }

    // Complex conjunctions detection
    final conjunctionsFound = <String>[];
    for (final conj in _complexConjunctions) {
      if (RegExp(r'\b' + RegExp.escape(conj) + r'\b', caseSensitive: false)
          .hasMatch(fullUserText)) {
        conjunctionsFound.add(conj);
      }
    }

    // Advanced vocabulary detection
    final advancedFound = <String>[];
    for (final adv in _advancedVocabulary) {
      if (RegExp(r'\b' + RegExp.escape(adv) + r'\b', caseSensitive: false)
          .hasMatch(fullUserText)) {
        advancedFound.add(adv);
      }
    }

    // Hedge words & Assertive words detection
    final hedgeFound = <String>[];
    for (final hedge in _hedgePhrases) {
      if (RegExp(r'\b' + RegExp.escape(hedge) + r'\b', caseSensitive: false)
          .hasMatch(fullUserText)) {
        hedgeFound.add(hedge);
      }
    }

    final assertiveFound = <String>[];
    for (final ass in _assertivePhrases) {
      if (RegExp(r'\b' + RegExp.escape(ass) + r'\b', caseSensitive: false)
          .hasMatch(fullUserText)) {
        assertiveFound.add(ass);
      }
    }

    // Repeated crutch word detection (non-stopwords repeated >= 3 times)
    final wordFrequency = <String, int>{};
    for (final w in words) {
      if (w.length >= 4 && !_stopWords.contains(w)) {
        wordFrequency[w] = (wordFrequency[w] ?? 0) + 1;
      }
    }
    final repeatedCrutches = <String, int>{};
    wordFrequency.forEach((word, count) {
      if (count >= 3 && !_advancedVocabulary.contains(word)) {
        repeatedCrutches[word] = count;
      }
    });

    // Grammar and syntactic error checks
    final grammarIssues = _detectGrammarIssues(fullUserText);

    // STAR framework markers detection
    int starCount = 0;
    if (RegExp(r'\b(when|during|in my past project|in our team|last year|last semester)\b',
            caseSensitive: false)
        .hasMatch(fullUserText)) {
      starCount++; // Situation
    }
    if (RegExp(r'\b(task|requirement|responsibility|goal|needed to|had to|assigned to)\b',
            caseSensitive: false)
        .hasMatch(fullUserText)) {
      starCount++; // Task
    }
    if (RegExp(r'\b(implemented|refactored|designed|built|analyzed|scheduled|coordinated|collaborated)\b',
            caseSensitive: false)
        .hasMatch(fullUserText)) {
      starCount++; // Action
    }
    if (RegExp(r'\b(as a result|achieved|reduced|improved|succeeded|zero errors|delivered)\b',
            caseSensitive: false)
        .hasMatch(fullUserText)) {
      starCount++; // Result
    }

    // Question-Answer Relevance & Active Listening
    final relevanceRatio = _calculateQuestionRelevance(userMessages, aiMessages);

    // Domain & Technical keywords
    final techKeywordsFound = <String>[];
    final allDomainTerms = <String>{
      ...technicalSkills.map((s) => s.toLowerCase()),
      if (role != null) ...role.toLowerCase().split(' '),
      'flutter', 'dart', 'clean', 'bloc', 'getx', 'domain', 'layer', 'layers',
      'testability', 'modularity', 'result', 'error', 'exceptions', 'stateless',
      'stateful', 'element', 'widget', 'database', 'sql', 'nosql', 'api',
      'kafka', 'redis', 'queue', 'cache', 'oauth', 'jwt', 'latency', 'cluster',
      'circuit breaker', 'dlq', 'replication', 'architecture', 'postgresql',
    };

    int techKeywordHits = 0;
    for (final term in allDomainTerms) {
      if (term.length < 3) continue;
      final hits = RegExp(r'\b' + RegExp.escape(term) + r'\b',
              caseSensitive: false)
          .allMatches(fullUserText)
          .length;
      if (hits > 0) {
        techKeywordHits += hits;
        techKeywordsFound.add(term);
      }
    }

    // Extract key topical anchors discussed by student
    final keyTopicAnchors = techKeywordsFound.isNotEmpty
        ? techKeywordsFound.take(4).toList()
        : words.where((w) => w.length >= 5 && !_stopWords.contains(w)).take(4).toList();

    return _LinguisticEvidence(
      totalWords: totalWords,
      avgWordsPerAnswer: avgWordsPerAnswer,
      uniqueWordsCount: uniqueWords.length,
      lexicalDiversity: lexicalDiversity,
      advancedWordsFound: advancedFound,
      fillerCounts: fillerCounts,
      totalFillerCount: totalFillerCount,
      fillerRatio: fillerRatio,
      structuralConnectives: structuralFound,
      totalStructureCount: structuralFound.length,
      grammarIssues: grammarIssues,
      avgSentenceLength: avgSentenceLength,
      sentenceLengthVariance: sentenceVariance,
      complexConjunctions: conjunctionsFound,
      hedgePhrases: hedgeFound,
      assertivePhrases: assertiveFound,
      repeatedCrutches: repeatedCrutches,
      questionRelevanceRatio: relevanceRatio,
      techKeywordHits: techKeywordHits,
      techKeywordsFound: techKeywordsFound,
      starElementsCount: starCount,
      keyTopicAnchors: keyTopicAnchors,
    );
  }

  /// Detects real syntactic and grammatical discrepancies in transcript text.
  static List<String> _detectGrammarIssues(String text) {
    final issues = <String>[];

    // Subject-verb agreement (3rd person singular with plural verb)
    final svaMatch = RegExp(r'\b(he|she|it)\s+(do|don\x27t|have|were|are)\b',
            caseSensitive: false)
        .firstMatch(text);
    if (svaMatch != null) {
      issues.add(
          'Subject-verb agreement ("${svaMatch.group(0)}" should use singular verb)');
    }

    // Subject-verb agreement (Plural subject with singular verb)
    final pluralSvaMatch = RegExp(
            r'\b(they|we|you)\s+(does|doesn\x27t|has|was|is)\b',
            caseSensitive: false)
        .firstMatch(text);
    if (pluralSvaMatch != null) {
      issues.add(
          'Subject-verb agreement ("${pluralSvaMatch.group(0)}" should use plural verb)');
    }

    // Double comparatives / superlatives
    final compMatch = RegExp(
            r'\bmore\s+(better|faster|easier|bigger|smaller|greater|simpler)\b',
            caseSensitive: false)
        .firstMatch(text);
    if (compMatch != null) {
      issues.add('Redundant double comparative ("${compMatch.group(0)}")');
    }

    // Double modal auxiliaries
    final modalMatch =
        RegExp(r'\b(could\s+able\s+to|can\s+able\s+to|will\s+can)\b',
                caseSensitive: false)
            .firstMatch(text);
    if (modalMatch != null) {
      issues.add('Redundant modal auxiliary ("${modalMatch.group(0)}")');
    }

    // Incorrect past tense after auxiliary
    final auxPastMatch = RegExp(
            r'\b(did|didn\x27t|do|does|doesn\x27t)\s+(went|saw|came|took|made|did|had|bought|thought)\b',
            caseSensitive: false)
        .firstMatch(text);
    if (auxPastMatch != null) {
      issues.add(
          'Incorrect past tense after auxiliary ("${auxPastMatch.group(0)}" should use base verb)');
    }

    // Redundant preposition collocations
    if (RegExp(r'\bdiscuss\s+about\b', caseSensitive: false).hasMatch(text)) {
      issues.add(
          'Redundant preposition collocation ("discuss about" should be "discuss")');
    }
    if (RegExp(r'\bcope\s+up\s+with\b', caseSensitive: false).hasMatch(text)) {
      issues.add(
          'Non-standard idiom ("cope up with" should be "cope with")');
    }

    return issues;
  }

  /// Calculates turn-by-turn prompt-response semantic keyword relevance.
  static double _calculateQuestionRelevance(
    List<TranscriptMessage> userMessages,
    List<TranscriptMessage> aiMessages,
  ) {
    if (userMessages.isEmpty || aiMessages.isEmpty) return 0.85;

    int relevantTurns = 0;
    final turnsToExamine = math.min(userMessages.length, aiMessages.length);

    for (int i = 0; i < turnsToExamine; i++) {
      final aiWords = aiMessages[i]
          .text
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 4 && !_stopWords.contains(w))
          .toSet();

      final userWords = userMessages[i]
          .text
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 3)
          .toSet();

      final shared = aiWords.intersection(userWords);
      // If student answer shares key anchors or is a detailed answer > 15 words
      if (shared.isNotEmpty || userWords.length >= 15) {
        relevantTurns++;
      }
    }

    return turnsToExamine > 0 ? (relevantTurns / turnsToExamine) : 0.85;
  }

  /// Evaluates mock interview performance grounded in real candidate responses.
  static SessionEvaluationResult _evaluateMockInterview({
    required _LinguisticEvidence evidence,
    required String role,
    required DifficultyLevel difficulty,
    required List<String> technicalSkills,
    required List<String> softSkills,
    String? targetCompany,
  }) {
    // 1. Confidence (55-98)
    int confidenceScore = 75;
    if (evidence.avgWordsPerAnswer >= 15) {
      confidenceScore += 9;
    } else if (evidence.avgWordsPerAnswer >= 10) {
      confidenceScore += 4;
    } else {
      confidenceScore -= 6;
    }
    confidenceScore -= (evidence.fillerRatio * 35).round();
    confidenceScore -= math.min(8, evidence.hedgePhrases.length * 3);
    confidenceScore += math.min(6, evidence.assertivePhrases.length * 2);
    confidenceScore = confidenceScore.clamp(55, 98);

    // 2. Communication Skills (55-98)
    int communicationScore = 72;
    communicationScore += (evidence.lexicalDiversity * 18).round();
    communicationScore += math.min(8, evidence.complexConjunctions.length * 2);
    communicationScore += (evidence.avgWordsPerAnswer >= 12 ? 6 : -3);
    communicationScore -= math.min(10, evidence.grammarIssues.length * 4);
    communicationScore = communicationScore.clamp(55, 98);

    // 3. Answer Quality (55-98)
    int answerQualityScore = 70;
    answerQualityScore += (evidence.avgWordsPerAnswer >= 20 ? 14 : (evidence.avgWordsPerAnswer >= 10 ? 8 : -6));
    answerQualityScore += math.min(8, (evidence.questionRelevanceRatio * 10).round());
    answerQualityScore += math.min(6, evidence.starElementsCount * 2);
    answerQualityScore = answerQualityScore.clamp(55, 98);

    // 4. Technical Knowledge (55-98)
    int techKnowledgeScore = 65;
    techKnowledgeScore += math.min(28, evidence.techKeywordHits * 3 + evidence.advancedWordsFound.length * 2);
    techKnowledgeScore = techKnowledgeScore.clamp(55, 98);

    // 5. Problem-Solving Skills (55-98)
    int problemSolvingScore = 70;
    problemSolvingScore += math.min(14, evidence.totalStructureCount * 3);
    problemSolvingScore += math.min(10, evidence.starElementsCount * 3);
    problemSolvingScore += (evidence.avgWordsPerAnswer >= 14 ? 4 : 0);
    problemSolvingScore = problemSolvingScore.clamp(55, 98);

    // 6. Answer Structure (55-98)
    int answerStructureScore = 68;
    answerStructureScore += math.min(16, evidence.totalStructureCount * 4);
    answerStructureScore += math.min(10, evidence.starElementsCount * 3);
    if (evidence.sentenceLengthVariance >= 3.0) {
      answerStructureScore += 3;
    }
    answerStructureScore = answerStructureScore.clamp(55, 98);

    // 7. English Fluency (55-98)
    int fluencyScore = 74;
    fluencyScore += (evidence.lexicalDiversity * 16).round();
    fluencyScore -= (evidence.fillerRatio * 35).round();
    if (evidence.avgSentenceLength >= 10 && evidence.avgSentenceLength <= 24) {
      fluencyScore += 5;
    }
    fluencyScore = fluencyScore.clamp(55, 98);

    // 8. Professionalism (60-98)
    int professionalismScore = 76;
    professionalismScore += math.min(12, evidence.advancedWordsFound.length * 2);
    professionalismScore += (softSkills.contains('Communication') ? 4 : 0);
    professionalismScore -= math.min(10, evidence.grammarIssues.length * 3);
    professionalismScore = professionalismScore.clamp(60, 98);

    // 9. Interview Readiness (55-98)
    int readinessScore = ((confidenceScore * 0.3) +
            (answerQualityScore * 0.3) +
            (techKnowledgeScore * 0.25) +
            (answerStructureScore * 0.15))
        .round()
        .clamp(55, 98);

    // 10. Response Relevance (55-98)
    int relevanceScore = 72;
    relevanceScore += (evidence.questionRelevanceRatio * 20).round();
    relevanceScore += (evidence.avgWordsPerAnswer >= 10 ? 6 : -5);
    relevanceScore = relevanceScore.clamp(55, 98);

    final metricScores = [
      confidenceScore,
      communicationScore,
      answerQualityScore,
      techKnowledgeScore,
      problemSolvingScore,
      answerStructureScore,
      fluencyScore,
      professionalismScore,
      readinessScore,
      relevanceScore,
    ];
    final overall = (metricScores.reduce((a, b) => a + b) / metricScores.length).round();

    String getStatus(int s) {
      if (s >= 88) return 'Excellent';
      if (s >= 80) return 'Strong';
      if (s >= 72) return 'Good';
      return 'Needs Focus';
    }

    final metrics = [
      FeedbackMetric(title: 'Confidence', score: confidenceScore, icon: FeedbackMetric.iconForTitle('Confidence'), status: getStatus(confidenceScore)),
      FeedbackMetric(title: 'Communication Skills', score: communicationScore, icon: FeedbackMetric.iconForTitle('Communication Skills'), status: getStatus(communicationScore)),
      FeedbackMetric(title: 'Answer Quality', score: answerQualityScore, icon: FeedbackMetric.iconForTitle('Answer Quality'), status: getStatus(answerQualityScore)),
      FeedbackMetric(title: 'Technical Knowledge', score: techKnowledgeScore, icon: FeedbackMetric.iconForTitle('Technical Knowledge'), status: getStatus(techKnowledgeScore)),
      FeedbackMetric(title: 'Problem-Solving Skills', score: problemSolvingScore, icon: FeedbackMetric.iconForTitle('Problem-Solving Skills'), status: getStatus(problemSolvingScore)),
      FeedbackMetric(title: 'Answer Structure', score: answerStructureScore, icon: FeedbackMetric.iconForTitle('Answer Structure'), status: getStatus(answerStructureScore)),
      FeedbackMetric(title: 'English Fluency', score: fluencyScore, icon: FeedbackMetric.iconForTitle('English Fluency'), status: getStatus(fluencyScore)),
      FeedbackMetric(title: 'Professionalism', score: professionalismScore, icon: FeedbackMetric.iconForTitle('Professionalism'), status: getStatus(professionalismScore)),
      FeedbackMetric(title: 'Interview Readiness', score: readinessScore, icon: FeedbackMetric.iconForTitle('Interview Readiness'), status: getStatus(readinessScore)),
      FeedbackMetric(title: 'Response Relevance', score: relevanceScore, icon: FeedbackMetric.iconForTitle('Response Relevance'), status: getStatus(relevanceScore)),
    ];

    String grade;
    if (overall >= 85) {
      grade = 'Ready for Next Round';
    } else if (overall >= 75) {
      grade = 'Good Potential';
    } else {
      grade = 'Needs Preparation';
    }

    // Dynamic, evidence-grounded summary
    final companyNote = (targetCompany != null && targetCompany.isNotEmpty) ? ' for $targetCompany' : '';
    final domainTermsSummary = evidence.techKeywordsFound.isNotEmpty
        ? evidence.techKeywordsFound.take(3).join(', ')
        : 'core technical concepts';

    final summary = overall >= 85
        ? 'High-impact candidate performance in the $role interview$companyNote. Effectively articulated $domainTermsSummary with crisp, structured reasoning and zero major speech hesitations.'
        : (overall >= 75
            ? 'Solid candidate foundation for $role with demonstrated awareness of $domainTermsSummary. Clear conversational posture with specific opportunities to elaborate on architectural trade-offs.'
            : 'Demonstrated initial conceptual familiarity with $role topics, but answers require deeper technical substance, fewer hesitation markers, and systematic STAR framing.');

    // Dynamic evidence-based key strengths
    final strengths = <String>[];
    if (techKnowledgeScore >= 75 && evidence.techKeywordsFound.isNotEmpty) {
      strengths.add(
          'Technical Domain Depth: Accurately articulated engineering principles relating to ${evidence.techKeywordsFound.take(3).join(', ')}.');
    }
    if (evidence.totalFillerCount == 0) {
      strengths.add(
          'Fluent Speech Delivery: Maintained a confident, continuous delivery with zero filler words across ${evidence.totalWords} words spoken.');
    } else if (evidence.fillerRatio < 0.03) {
      strengths.add(
          'Controlled Cadence: Maintained crisp verbal pacing with minimal filler disfluencies throughout responses.');
    }
    if (evidence.structuralConnectives.isNotEmpty) {
      strengths.add(
          'Structured Framing: Effectively employed logical connectives (${evidence.structuralConnectives.take(3).map((c) => '"$c"').join(', ')}) to organize thoughts sequentially.');
    }
    if (evidence.advancedWordsFound.isNotEmpty) {
      strengths.add(
          'Sophisticated Vocabulary: Naturally integrated industry-standard vocabulary (${evidence.advancedWordsFound.take(3).map((w) => '"$w"').join(', ')}) in relevant context.');
    }
    if (strengths.length < 3) {
      strengths.add(
          'Direct Question Alignment: Consistently addressed the interviewer\'s core prompts with on-topic responses.');
    }

    // Dynamic evidence-based areas to improve
    final areasToImprove = <String>[];
    if (evidence.totalFillerCount > 0) {
      final fillerDetails = evidence.fillerCounts.entries
          .map((e) => '"${e.key}" (${e.value}x)')
          .join(', ');
      areasToImprove.add(
          'Filler Word Control: Detected ${evidence.totalFillerCount} verbal filler(s) ($fillerDetails). Practice replacing verbal crutches with silent 1-second pauses.');
    }
    if (evidence.grammarIssues.isNotEmpty) {
      areasToImprove.add(
          'Grammar Precision: Detected grammatical discrepancies (${evidence.grammarIssues.first}). Ensure verb forms agree strictly with subject number and tense.');
    }
    if (evidence.repeatedCrutches.isNotEmpty) {
      final crutch = evidence.repeatedCrutches.keys.first;
      areasToImprove.add(
          'Lexical Variety: Noticeable repetition of the term "$crutch" (${evidence.repeatedCrutches[crutch]} times). Substitute with varied technical synonyms.');
    }
    if (evidence.avgWordsPerAnswer < 14) {
      areasToImprove.add(
          'Response Depth: Candidate answers averaged ${evidence.avgWordsPerAnswer.round()} words. Provide more comprehensive explanations citing tangible project results.');
    }
    if (evidence.starElementsCount < 2) {
      areasToImprove.add(
          'STAR Framework Framing: Structure answers explicitly with Situation, Task, Action, and measurable Result for behavioral and technical prompts.');
    }
    if (evidence.hedgePhrases.isNotEmpty) {
      areasToImprove.add(
          'Assertive Language: Replace tentative phrasing (${evidence.hedgePhrases.take(2).map((h) => '"$h"').join(', ')}) with confident, direct statements of your experience.');
    }
    if (areasToImprove.length < 2) {
      areasToImprove.add(
          'Architectural Trade-offs: Proactively articulate trade-offs (e.g. latency vs consistency, memory vs CPU) before selecting an implementation.');
    }

    // Evidence-based actionable tips
    final tips = <String>[
      if (evidence.totalFillerCount > 0)
        'Use the "pause-and-breathe" technique: take a 2-second breath before transitioning points instead of vocalizing fillers.'
      else
        'Practice timed 2-minute answers to keep pace with rapid interview follow-up questions.',
      if (evidence.starElementsCount < 3)
        'Conclude complex answers with a 1-sentence outcome verifying you directly solved the prompt.'
      else
        'Frame past project achievements with measurable metrics (e.g. "reduced latency by 20%", "migrated in 4 days with zero regressions").',
      'Briefly summarize your architectural approach upfront before diving into deep code implementation details.',
    ];

    return SessionEvaluationResult(
      overallScore: overall,
      overallGrade: grade,
      summary: summary,
      metrics: metrics,
      keyStrengths: strengths,
      areasToImprove: areasToImprove,
      improvementTips: tips,
    );
  }

  /// Evaluates English conversation practice grounded in real student dialogue.
  static SessionEvaluationResult _evaluateEnglishConversation({
    required _LinguisticEvidence evidence,
    required String topic,
    required DifficultyLevel difficulty,
  }) {
    // 1. English Fluency (55-98)
    int fluencyScore = 74;
    fluencyScore += (evidence.avgWordsPerAnswer >= 10 ? 10 : -5);
    fluencyScore -= (evidence.fillerRatio * 35).round();
    if (evidence.avgSentenceLength >= 8 && evidence.avgSentenceLength <= 22) {
      fluencyScore += 5;
    }
    fluencyScore = fluencyScore.clamp(55, 98);

    // 2. Grammar (55-98)
    int grammarScore = 90;
    grammarScore -= math.min(25, evidence.grammarIssues.length * 6);
    grammarScore += math.min(6, evidence.complexConjunctions.length * 2);
    grammarScore = grammarScore.clamp(55, 98);

    // 3. Vocabulary (55-98)
    int vocabScore = 70;
    vocabScore += (evidence.lexicalDiversity * 20).round();
    vocabScore += math.min(10, evidence.advancedWordsFound.length * 3);
    vocabScore -= math.min(8, evidence.repeatedCrutches.length * 3);
    vocabScore = vocabScore.clamp(55, 98);

    // 4. Pronunciation & Pacing (60-98)
    int pronunciationScore = 78;
    pronunciationScore += (evidence.fillerRatio < 0.02 ? 8 : -(evidence.fillerRatio * 20).round());
    pronunciationScore += (evidence.avgWordsPerAnswer >= 8 ? 6 : -3);
    pronunciationScore = pronunciationScore.clamp(60, 98);

    // 5. Confidence (55-98)
    int confidenceScore = 74;
    confidenceScore += (evidence.totalWords >= 25 ? 10 : -4);
    confidenceScore -= (evidence.fillerRatio * 30).round();
    confidenceScore -= math.min(6, evidence.hedgePhrases.length * 3);
    confidenceScore += math.min(6, evidence.assertivePhrases.length * 2);
    confidenceScore = confidenceScore.clamp(55, 98);

    // 6. Sentence Formation (55-98)
    int sentenceFormationScore = 72;
    sentenceFormationScore += (evidence.avgWordsPerAnswer >= 12 ? 8 : 2);
    sentenceFormationScore += math.min(10, evidence.complexConjunctions.length * 2);
    sentenceFormationScore -= math.min(10, evidence.grammarIssues.length * 4);
    sentenceFormationScore = sentenceFormationScore.clamp(55, 98);

    // 7. Speaking Clarity (60-98)
    int speakingClarityScore = 76;
    speakingClarityScore += (evidence.lexicalDiversity * 14).round();
    speakingClarityScore += (evidence.totalStructureCount > 0 ? 5 : 0);
    speakingClarityScore -= (evidence.totalFillerCount > 3 ? 6 : 0);
    speakingClarityScore = speakingClarityScore.clamp(60, 98);

    // 8. Comprehension (60-98)
    int comprehensionScore = 76;
    comprehensionScore += (evidence.questionRelevanceRatio * 18).round();
    comprehensionScore = comprehensionScore.clamp(60, 98);

    // 9. Conversation Skills (55-98)
    int conversationSkillsScore = 74;
    conversationSkillsScore += (evidence.avgWordsPerAnswer >= 10 ? 10 : -4);
    conversationSkillsScore += (evidence.questionRelevanceRatio >= 0.7 ? 8 : 2);
    conversationSkillsScore += math.min(6, evidence.advancedWordsFound.length * 2);
    conversationSkillsScore = conversationSkillsScore.clamp(55, 98);

    // 10. Filler Word Control (50-98)
    int fillerWordScore;
    if (evidence.totalFillerCount == 0) {
      fillerWordScore = 96;
    } else if (evidence.totalFillerCount == 1) {
      fillerWordScore = 91;
    } else if (evidence.totalFillerCount == 2) {
      fillerWordScore = 86;
    } else if (evidence.totalFillerCount == 3) {
      fillerWordScore = 80;
    } else if (evidence.totalFillerCount == 4) {
      fillerWordScore = 75;
    } else {
      fillerWordScore = math.max(50, 75 - (evidence.totalFillerCount - 4) * 4);
    }

    final metricScores = [
      fluencyScore,
      grammarScore,
      vocabScore,
      pronunciationScore,
      confidenceScore,
      sentenceFormationScore,
      speakingClarityScore,
      comprehensionScore,
      conversationSkillsScore,
      fillerWordScore,
    ];
    final overall = (metricScores.reduce((a, b) => a + b) / metricScores.length).round();

    String getStatus(int s) {
      if (s >= 88) return 'Excellent';
      if (s >= 80) return 'Strong';
      if (s >= 72) return 'Good';
      return 'Needs Focus';
    }

    final metrics = [
      FeedbackMetric(title: 'English Fluency', score: fluencyScore, icon: FeedbackMetric.iconForTitle('English Fluency'), status: getStatus(fluencyScore)),
      FeedbackMetric(title: 'Grammar', score: grammarScore, icon: FeedbackMetric.iconForTitle('Grammar'), status: getStatus(grammarScore)),
      FeedbackMetric(title: 'Vocabulary', score: vocabScore, icon: FeedbackMetric.iconForTitle('Vocabulary'), status: getStatus(vocabScore)),
      FeedbackMetric(title: 'Pronunciation', score: pronunciationScore, icon: FeedbackMetric.iconForTitle('Pronunciation'), status: getStatus(pronunciationScore)),
      FeedbackMetric(title: 'Confidence', score: confidenceScore, icon: FeedbackMetric.iconForTitle('Confidence'), status: getStatus(confidenceScore)),
      FeedbackMetric(title: 'Sentence Formation', score: sentenceFormationScore, icon: FeedbackMetric.iconForTitle('Sentence Formation'), status: getStatus(sentenceFormationScore)),
      FeedbackMetric(title: 'Speaking Clarity', score: speakingClarityScore, icon: FeedbackMetric.iconForTitle('Speaking Clarity'), status: getStatus(speakingClarityScore)),
      FeedbackMetric(title: 'Comprehension', score: comprehensionScore, icon: FeedbackMetric.iconForTitle('Comprehension'), status: getStatus(comprehensionScore)),
      FeedbackMetric(title: 'Conversation Skills', score: conversationSkillsScore, icon: FeedbackMetric.iconForTitle('Conversation Skills'), status: getStatus(conversationSkillsScore)),
      FeedbackMetric(title: 'Filler Word Control', score: fillerWordScore, icon: FeedbackMetric.iconForTitle('Filler Word Control'), status: getStatus(fillerWordScore)),
    ];

    String grade;
    if (overall >= 85) {
      grade = 'Fluent & Natural';
    } else if (overall >= 75) {
      grade = 'Conversational & Clear';
    } else {
      grade = 'Developing Fluency';
    }

    // Dynamic, evidence-grounded summary
    final topicEvidence = evidence.keyTopicAnchors.isNotEmpty
        ? 'focusing on ${evidence.keyTopicAnchors.take(3).join(', ')}'
        : 'during the session';

    final summary = overall >= 85
        ? 'Spoke with natural fluency and spontaneous rhythm on "$topic", $topicEvidence. Strong comprehension and expressive sentence formation.'
        : (overall >= 75
            ? 'Good conversational confidence and active listening on "$topic", $topicEvidence. Steady pacing with targeted room for vocabulary expansion.'
            : 'Demonstrated good communicative effort on "$topic", but responses would benefit from longer sentence structures and fewer hesitation pauses.');

    // Dynamic evidence-based key strengths
    final strengths = <String>[];
    if (evidence.totalFillerCount == 0) {
      strengths.add(
          'Flawless Filler Control: Spoke cleanly without any verbal fillers ("um", "like") across ${evidence.totalWords} spoken words.');
    } else if (evidence.fillerRatio < 0.03) {
      strengths.add(
          'Pacing & Rhythm: Maintained smooth conversational flow with very low speech disfluency.');
    }
    if (evidence.complexConjunctions.isNotEmpty) {
      strengths.add(
          'Multi-Clause Sentence Formation: Formed natural compound sentences using varied conjunctions (${evidence.complexConjunctions.take(3).map((c) => '"$c"').join(', ')}).');
    }
    if (evidence.advancedWordsFound.isNotEmpty) {
      strengths.add(
          'Expressive Vocabulary: Appropriately used rich conversational expressions (${evidence.advancedWordsFound.take(3).map((w) => '"$w"').join(', ')}).');
    }
    if (evidence.grammarIssues.isEmpty) {
      strengths.add(
          'Grammatical Accuracy: Maintained accurate tenses and subject-verb consistency throughout all dialogue turns.');
    }
    if (strengths.length < 3) {
      strengths.add(
          'Contextual Comprehension: Responded promptly and accurately to the conversational coach\'s questions.');
    }

    // Dynamic evidence-based areas to improve
    final areasToImprove = <String>[];
    if (evidence.totalFillerCount > 0) {
      final fillerDetails = evidence.fillerCounts.entries
          .map((e) => '"${e.key}" (${e.value}x)')
          .join(', ');
      areasToImprove.add(
          'Filler Reduction: Detected ${evidence.totalFillerCount} verbal filler(s) ($fillerDetails). Practice brief silent pauses when transitioning thoughts.');
    }
    if (evidence.grammarIssues.isNotEmpty) {
      areasToImprove.add(
          'Grammar Correction: Discrepancy observed (${evidence.grammarIssues.first}). Ensure verb tense and agreement match the clause subject.');
    }
    if (evidence.repeatedCrutches.isNotEmpty) {
      final crutch = evidence.repeatedCrutches.keys.first;
      areasToImprove.add(
          'Repetitive Phrasing: Detected recurring usage of "$crutch" (${evidence.repeatedCrutches[crutch]} times). Practice replacing with diverse synonyms.');
    }
    if (evidence.avgWordsPerAnswer < 12) {
      areasToImprove.add(
          'Response Elaboration: Answers averaged ${evidence.avgWordsPerAnswer.round()} words. Expand thoughts by explaining your personal reasoning and adding details.');
    }
    if (evidence.complexConjunctions.isEmpty) {
      areasToImprove.add(
          'Compound Sentences: Link simple thoughts using subordinating conjunctions ("although", "whereas", "while") to develop conversational variety.');
    }
    if (areasToImprove.length < 2) {
      areasToImprove.add(
          'Idiomatic Collocations: Incorporate more conversational idioms and phrasal verbs suited to natural daily dialogue.');
    }

    // Evidence-based actionable tips
    final tips = <String>[
      if (evidence.totalFillerCount > 0)
        'Pause intentionally for 1-2 seconds instead of filling thinking time with "um" or "like".'
      else
        'Read dialogue transcripts out loud for 10 minutes daily to internalize native sentence rhythm.',
      if (evidence.avgWordsPerAnswer < 15)
        'Use the "Detail + Why" technique: after stating a fact, add two sentences explaining why or how it happened.'
      else
        'Practice shadow-reading English podcasts or audiobooks to refine syllable stress and sentence intonation.',
      'Use the 3-second rule: take a gentle breath, mentally frame the first noun, then speak smoothly.',
    ];

    return SessionEvaluationResult(
      overallScore: overall,
      overallGrade: grade,
      summary: summary,
      metrics: metrics,
      keyStrengths: strengths,
      areasToImprove: areasToImprove,
      improvementTips: tips,
    );
  }

  /// Computes speaking metrics deterministically in code (WPM, filler count,
  /// answer lengths, and weakest user answer) for prompt injection and scoring.
  static SpeakingMetricsSummary computeSpeakingMetrics(
    List<TranscriptMessage> transcriptHistory, {
    Duration? sessionDuration,
  }) {
    final userMessages = transcriptHistory
        .where((m) => !m.isAi && m.text.trim().isNotEmpty)
        .toList();

    if (userMessages.isEmpty) {
      return const SpeakingMetricsSummary(
        wordsPerMinute: 0,
        fillerCount: 0,
        answerCount: 0,
        avgAnswerWords: 0,
        minAnswerWords: 0,
        maxAnswerWords: 0,
        weakestAnswer: '',
      );
    }

    int totalWords = 0;
    int fillerCount = 0;
    int minWords = 1 << 20;
    int maxWords = 0;
    String weakest = userMessages.first.text.trim();
    int weakestScore = 1 << 20;

    for (final msg in userMessages) {
      final text = msg.text.trim();
      final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      final count = words.length;
      totalWords += count;
      if (count < minWords) minWords = count;
      if (count > maxWords) maxWords = count;

      int msgFillers = 0;
      for (final filler in _fillerWords) {
        final hits = RegExp(
          r'\b' + RegExp.escape(filler) + r'\b',
          caseSensitive: false,
        ).allMatches(text).length;
        msgFillers += hits;
      }
      fillerCount += msgFillers;

      // Identify the weakest answer (shortest + most fillers relative to length)
      final qualityHeuristic = count - (msgFillers * 3);
      if (qualityHeuristic < weakestScore) {
        weakestScore = qualityHeuristic;
        weakest = text;
      }
    }

    // Estimate candidate speaking time (~55% of active session duration, min 15s)
    final durationSecs = (sessionDuration != null && sessionDuration.inSeconds >= 10)
        ? sessionDuration.inSeconds * 0.6
        : math.max(20.0, userMessages.length * 15.0);
    final wpm = durationSecs > 0 ? (totalWords / (durationSecs / 60.0)) : 0.0;

    return SpeakingMetricsSummary(
      wordsPerMinute: wpm,
      fillerCount: fillerCount,
      answerCount: userMessages.length,
      avgAnswerWords: totalWords / userMessages.length,
      minAnswerWords: minWords == (1 << 20) ? 0 : minWords,
      maxAnswerWords: maxWords,
      weakestAnswer: weakest,
    );
  }

  /// Expands compact AI core scores into the 10 module-specific FeedbackMetric cards.
  static List<FeedbackMetric> buildMetricsFromCoreScores({
    required PracticeModule module,
    required int overallScore,
    required int communication,
    required int fluency,
    required int grammar,
    required int confidence,
    required int technicalRelevance,
    required SpeakingMetricsSummary speakingMetrics,
  }) {
    String statusFor(int s) {
      if (s >= 90) return 'Excellent';
      if (s >= 75) return 'Strong';
      if (s >= 60) return 'Good';
      return 'Needs Improvement';
    }

    FeedbackMetric metric(String title, int rawScore) {
      final score = rawScore.clamp(0, 100);
      return FeedbackMetric(
        title: title,
        score: score,
        icon: FeedbackMetric.iconForTitle(title),
        status: statusFor(score),
      );
    }

    final fillerPenalty = (speakingMetrics.fillerCount * 5).clamp(0, 40);
    final fillerControl = (96 - fillerPenalty).clamp(45, 98);
    final depthBonus = speakingMetrics.avgAnswerWords >= 15 ? 4 : -4;

    if (module == PracticeModule.mockInterview) {
      return [
        metric('Confidence', confidence),
        metric('Communication Skills', communication),
        metric('Answer Quality', ((technicalRelevance + communication) / 2).round() + depthBonus),
        metric('Technical Knowledge', technicalRelevance),
        metric('Problem-Solving Skills', ((technicalRelevance + overallScore) / 2).round()),
        metric('Answer Structure', ((communication + grammar) / 2).round()),
        metric('English Fluency', fluency),
        metric('Professionalism', ((communication + confidence) / 2).round()),
        metric('Interview Readiness', overallScore),
        metric('Response Relevance', technicalRelevance),
      ];
    }

    return [
      metric('English Fluency', fluency),
      metric('Grammar', grammar),
      metric('Vocabulary', ((communication + fluency) / 2).round()),
      metric('Pronunciation', ((fluency + confidence) / 2).round()),
      metric('Confidence', confidence),
      metric('Sentence Formation', ((grammar + communication) / 2).round()),
      metric('Speaking Clarity', ((fluency + communication) / 2).round()),
      metric('Comprehension', technicalRelevance),
      metric('Conversation Skills', communication),
      metric('Filler Word Control', fillerControl),
    ];
  }

  static FeedbackMetric emptyMetric(String title, String status) {
    return FeedbackMetric(
      title: title,
      score: 0,
      icon: FeedbackMetric.iconForTitle(title),
      status: status,
    );
  }

  static List<FeedbackMetric> _emptyInterviewMetrics() {
    return [
      'Confidence', 'Communication Skills', 'Answer Quality', 'Technical Knowledge',
      'Problem-Solving Skills', 'Answer Structure', 'English Fluency', 'Professionalism',
      'Interview Readiness', 'Response Relevance'
    ].map((title) => FeedbackMetric(
      title: title,
      score: 0,
      icon: FeedbackMetric.iconForTitle(title),
      status: 'Unavailable',
    )).toList();
  }

  static List<FeedbackMetric> _emptyEnglishMetrics() {
    return [
      'English Fluency', 'Grammar', 'Vocabulary', 'Pronunciation', 'Confidence',
      'Sentence Formation', 'Speaking Clarity', 'Comprehension', 'Conversation Skills',
      'Filler Word Control'
    ].map((title) => FeedbackMetric(
      title: title,
      score: 0,
      icon: FeedbackMetric.iconForTitle(title),
      status: 'Unavailable',
    )).toList();
  }
}
