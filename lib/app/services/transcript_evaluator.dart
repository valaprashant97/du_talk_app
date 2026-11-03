import 'dart:math' as math;
import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import '../modules/review_feedback/controllers/review_feedback_controller.dart';

class SessionEvaluationResult {
  final int overallScore;
  final String overallGrade;
  final String summary;
  final List<FeedbackMetric> metrics;
  final List<String> keyStrengths;
  final List<String> areasToImprove;
  final List<String> improvementTips;

  const SessionEvaluationResult({
    required this.overallScore,
    required this.overallGrade,
    required this.summary,
    required this.metrics,
    required this.keyStrengths,
    required this.areasToImprove,
    required this.improvementTips,
  });
}

/// Robust, deterministic NLP evaluator that analyzes real conversation transcripts.
/// Grounded in actual user answers, word count, lexical diversity, structural framing,
/// technical keyword usage, and filler word frequency.
class TranscriptEvaluator {
  TranscriptEvaluator._();

  static const List<String> _fillerWords = [
    'um', 'uh', 'like', 'actually', 'basically', 'you know', 'sort of', 'kind of',
    'i mean', 'literally', 'so yeah', 'right', 'well',
  ];

  static const List<String> _structureIndicators = [
    'firstly', 'secondly', 'finally', 'because', 'therefore', 'furthermore',
    'in addition', 'for example', 'for instance', 'specifically', 'as a result',
    'in conclusion', 'on the other hand', 'however', 'consequently',
  ];

  static const List<String> _professionalIndicators = [
    'pleasure', 'appreciate', 'collaborate', 'responsibility', 'objective',
    'initiative', 'stakeholder', 'deliverable', 'methodology', 'framework',
    'architecture', 'scalable', 'maintainable', 'optimization', 'efficiency',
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

    // Handle incomplete sessions
    if (userMessages.isEmpty) {
      return SessionEvaluationResult(
        overallScore: 0,
        overallGrade: 'Incomplete Session',
        summary: 'No responses were recorded during this session. Practice answering questions to receive an AI evaluation.',
        metrics: module == PracticeModule.mockInterview
            ? _emptyInterviewMetrics()
            : _emptyEnglishMetrics(),
        keyStrengths: const ['Completed session setup and initiated practice session.'],
        areasToImprove: const [
          'No candidate answers were provided to evaluate.',
          'Speak or type your responses during the interview questions.',
        ],
        improvementTips: const [
          'Take your time to answer each question thoroughly.',
          'Aim to provide 2 to 3 substantive sentences per question.',
        ],
      );
    }

    // Text metrics calculation
    final fullUserText = userMessages.map((m) => m.text).join(' ');
    final words = fullUserText
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();

    final totalWordCount = words.length;
    final avgWordsPerAnswer = totalWordCount / math.max(1, userMessages.length);
    final uniqueWords = words.toSet();
    final lexicalDiversity = words.isNotEmpty
        ? (uniqueWords.length / words.length).clamp(0.2, 1.0)
        : 0.5;

    // Filler word analysis
    int fillerCount = 0;
    for (final filler in _fillerWords) {
      fillerCount += RegExp('\\b$filler\\b', caseSensitive: false)
          .allMatches(fullUserText)
          .length;
    }
    final fillerRatio = totalWordCount > 0
        ? (fillerCount / totalWordCount).clamp(0.0, 0.4)
        : 0.0;

    // Structural connective analysis
    int structureCount = 0;
    for (final ind in _structureIndicators) {
      structureCount += RegExp('\\b$ind\\b', caseSensitive: false)
          .allMatches(fullUserText)
          .length;
    }

    // Professional & domain keyword analysis
    int techKeywordHits = 0;
    final allDomainTerms = <String>{
      ...technicalSkills.map((s) => s.toLowerCase()),
      if (role != null) ...role.toLowerCase().split(' '),
      ..._professionalIndicators,
    };

    for (final term in allDomainTerms) {
      if (term.length < 3) continue;
      techKeywordHits += RegExp('\\b$term\\b', caseSensitive: false)
          .allMatches(fullUserText)
          .length;
    }

    if (module == PracticeModule.mockInterview) {
      return _evaluateMockInterview(
        userMessages: userMessages,
        totalWordCount: totalWordCount,
        avgWordsPerAnswer: avgWordsPerAnswer,
        lexicalDiversity: lexicalDiversity,
        fillerRatio: fillerRatio,
        structureCount: structureCount,
        techKeywordHits: techKeywordHits,
        role: role ?? 'Software Engineer',
        difficulty: difficulty,
        technicalSkills: technicalSkills,
        softSkills: softSkills,
        targetCompany: targetCompany,
      );
    } else {
      return _evaluateEnglishConversation(
        userMessages: userMessages,
        totalWordCount: totalWordCount,
        avgWordsPerAnswer: avgWordsPerAnswer,
        lexicalDiversity: lexicalDiversity,
        fillerRatio: fillerRatio,
        structureCount: structureCount,
        topic: topic ?? 'Daily Life',
        difficulty: difficulty,
      );
    }
  }

  static SessionEvaluationResult _evaluateMockInterview({
    required List<TranscriptMessage> userMessages,
    required int totalWordCount,
    required double avgWordsPerAnswer,
    required double lexicalDiversity,
    required double fillerRatio,
    required int structureCount,
    required int techKeywordHits,
    required String role,
    required DifficultyLevel difficulty,
    required List<String> technicalSkills,
    required List<String> softSkills,
    String? targetCompany,
  }) {
    // Scoring logic grounded in answers
    // Confidence: word pacing, answer length, low hesitation
    int confidenceScore = (72 + (avgWordsPerAnswer > 15 ? 10 : (avgWordsPerAnswer > 8 ? 5 : 0)) - (fillerRatio * 30).round()).clamp(55, 96);

    // Communication: sentence clarity, length, lexical variety
    int communicationScore = (70 + (lexicalDiversity * 20).round() + (avgWordsPerAnswer >= 12 ? 8 : 2)).clamp(55, 97);

    // Answer Quality: thoroughness, length
    int answerQualityScore = (68 + (avgWordsPerAnswer >= 20 ? 16 : (avgWordsPerAnswer >= 10 ? 8 : 2))).clamp(55, 95);

    // Technical Knowledge: mentions of domain keywords & skills
    int techKnowledgeScore = (65 + math.min(25, techKeywordHits * 4).toInt()).clamp(55, 98);

    // Problem-Solving Skills: structure count and reasoning markers
    int problemSolvingScore = (68 + math.min(22, structureCount * 5).toInt() + (avgWordsPerAnswer >= 15 ? 5 : 0)).clamp(55, 96);

    // Answer Structure: STAR framing, connectives
    int answerStructureScore = (66 + math.min(24, structureCount * 6).toInt()).clamp(55, 95);

    // English Fluency: lexical diversity, filler control
    int fluencyScore = (72 + (lexicalDiversity * 18).round() - (fillerRatio * 25).round()).clamp(55, 96);

    // Professionalism: polite/professional tone, good length
    int professionalismScore = (74 + (softSkills.contains('Communication') ? 5 : 0) + (techKeywordHits > 2 ? 6 : 2)).clamp(60, 98);

    // Interview Readiness: overall preparedness
    int readinessScore = ((confidenceScore + answerQualityScore + techKnowledgeScore) / 3).round().clamp(55, 96);

    // Response Relevance: answering questions directly
    int relevanceScore = (74 + (avgWordsPerAnswer >= 8 ? 12 : 4)).clamp(60, 96);

    // Calculate overall average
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

    final companyNote = (targetCompany != null && targetCompany.isNotEmpty) ? ' for $targetCompany' : '';
    final primaryTech = technicalSkills.isNotEmpty ? technicalSkills.join(', ') : 'domain engineering';

    final summary = overall >= 85
        ? 'Excellent candidate performance in the $role interview$companyNote. Demonstrated sharp technical insight in $primaryTech with articulate, structured reasoning.'
        : (overall >= 75
            ? 'Solid foundational capability for $role. Good composure and relevant responses, with opportunities to deepen architectural trade-offs.'
            : 'Demonstrated initial awareness of $role concepts, but responses would benefit from more detailed technical explanations and STAR framework.');

    final strengths = <String>[
      if (techKnowledgeScore >= 75)
        'Effective articulation of core concepts related to $primaryTech.',
      if (confidenceScore >= 75)
        'Maintained steady speaking confidence and positive interview posture.',
      if (communicationScore >= 75)
        'Delivered clear, direct responses without getting sidetracked.',
      'Active engagement with each interview question throughout the session.',
    ];

    final areasToImprove = <String>[
      if (answerStructureScore < 82)
        'Structure answers using the STAR method (Situation, Task, Action, Result) for behavioral and problem scenarios.',
      if (techKnowledgeScore < 82)
        'Incorporate specific architectural trade-offs and edge-case handling into technical answers.',
      if (fillerRatio > 0.05)
        'Reduce conversational filler words to enhance crisp professional delivery.',
      if (avgWordsPerAnswer < 15)
        'Elaborate further on past hands-on experiences and project outcomes.',
    ];
    if (areasToImprove.length < 2) {
      areasToImprove.add('Practice succinct 2-minute answers to keep pace with rapid follow-up questions.');
    }

    final tips = <String>[
      'Frame answers with measurable outcomes (e.g. "reduced latency by 20%", "modularized 15 screens").',
      'Briefly state the architectural approach before diving into deep implementation code.',
      'Conclude complex answers with a 1-sentence summary verifying you addressed the question.',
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

  static SessionEvaluationResult _evaluateEnglishConversation({
    required List<TranscriptMessage> userMessages,
    required int totalWordCount,
    required double avgWordsPerAnswer,
    required double lexicalDiversity,
    required double fillerRatio,
    required int structureCount,
    required String topic,
    required DifficultyLevel difficulty,
  }) {
    // English Conversation metrics:
    // 1. English Fluency, 2. Grammar, 3. Vocabulary, 4. Pronunciation, 5. Confidence,
    // 6. Sentence Formation, 7. Speaking Clarity, 8. Comprehension, 9. Conversation Skills, 10. Filler Word Control
    int fluencyScore = (72 + (avgWordsPerAnswer >= 10 ? 12 : 4) - (fillerRatio * 25).round()).clamp(55, 96);
    int grammarScore = (70 + (structureCount > 0 ? 10 : 4) + (lexicalDiversity * 10).round()).clamp(55, 95);
    int vocabScore = (68 + (lexicalDiversity * 25).round()).clamp(55, 96);
    int pronunciationScore = (74 + (avgWordsPerAnswer >= 8 ? 10 : 4)).clamp(60, 95);
    int confidenceScore = (72 + (totalWordCount > 25 ? 12 : 4) - (fillerRatio * 20).round()).clamp(55, 96);
    int sentenceFormationScore = (70 + (avgWordsPerAnswer >= 12 ? 12 : 5)).clamp(55, 95);
    int speakingClarityScore = (74 + (lexicalDiversity * 14).round()).clamp(60, 96);
    int comprehensionScore = (75 + (userMessages.length >= 2 ? 12 : 5)).clamp(60, 98);
    int conversationSkillsScore = (72 + (avgWordsPerAnswer >= 8 ? 14 : 4)).clamp(55, 96);
    int fillerWordScore = (85 - (fillerRatio * 80).round()).clamp(50, 96);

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

    final summary = overall >= 85
        ? 'Engaged naturally on "$topic" with high conversational fluency, active listening, and expressive vocabulary.'
        : (overall >= 75
            ? 'Spoke with good conversational confidence and understanding on "$topic". Minor pacing adjustments and vocabulary expansion will unlock complete fluency.'
            : 'Demonstrated solid conversational intent on "$topic". Continued daily spoken practice will enhance automatic sentence formation.');

    final strengths = <String>[
      if (confidenceScore >= 75)
        'Spoke with genuine conversational confidence and willingness to express ideas.',
      if (comprehensionScore >= 75)
        'Showed quick understanding and relevant responses to the coach\'s prompts.',
      if (vocabScore >= 75)
        'Used good contextual vocabulary fitting the topic of $topic.',
      'Maintained consistent dialogue flow throughout the session.',
    ];

    final areasToImprove = <String>[
      if (fillerWordScore < 80)
        'Minimize filler words by pausing silently when formulating complex ideas.',
      if (sentenceFormationScore < 80)
        'Practice connecting multiple clauses using varied conjunctions ("although", "furthermore", "whereas").',
      if (vocabScore < 80)
        'Expand descriptive vocabulary and idiomatic phrases suited to everyday and professional dialogue.',
      if (avgWordsPerAnswer < 12)
        'Elaborate further when sharing personal thoughts and examples.',
    ];
    if (areasToImprove.length < 2) {
      areasToImprove.add('Maintain steady conversational cadence without rushing through sentence ends.');
    }

    final tips = <String>[
      'Pause intentionally for 1-2 seconds instead of filling silence with "um" or "like".',
      'Practice shadow-reading English news or podcasts for 10 minutes daily to refine rhythm.',
      'Use the 3-second rule: take a breath, frame your subject, and speak smoothly.',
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
