import '../enums/practice_enums.dart';

/// Column definitions and numeric fallback helpers for the 11 decimal score
/// columns in Interview and Conversation reviews.
class EvaluationScoreColumns {
  EvaluationScoreColumns._();

  static const List<String> interviewScoreKeys = [
    'overall_score',
    'confidence_score',
    'communication_score',
    'answer_quality_score',
    'technical_knowledge_score',
    'problem_solving_score',
    'answer_structure_score',
    'english_fluency_score',
    'professionalism_score',
    'interview_readiness_score',
    'response_relevance_score',
  ];

  static const List<String> conversationScoreKeys = [
    'overall_score',
    'english_fluency_score',
    'grammar_score',
    'vocabulary_score',
    'pronunciation_score',
    'confidence_score',
    'sentence_formation_score',
    'speaking_clarity_score',
    'comprehension_score',
    'conversation_skill_score',
    'filler_word_score',
  ];

  static const Map<String, String> interviewKeyToMetricTitle = {
    'confidence_score': 'Confidence',
    'communication_score': 'Communication Skills',
    'answer_quality_score': 'Answer Quality',
    'technical_knowledge_score': 'Technical Knowledge',
    'problem_solving_score': 'Problem-Solving Skills',
    'answer_structure_score': 'Answer Structure',
    'english_fluency_score': 'English Fluency',
    'professionalism_score': 'Professionalism',
    'interview_readiness_score': 'Interview Readiness',
    'response_relevance_score': 'Response Relevance',
  };

  static const Map<String, String> conversationKeyToMetricTitle = {
    'english_fluency_score': 'English Fluency',
    'grammar_score': 'Grammar',
    'vocabulary_score': 'Vocabulary',
    'pronunciation_score': 'Pronunciation',
    'confidence_score': 'Confidence',
    'sentence_formation_score': 'Sentence Formation',
    'speaking_clarity_score': 'Speaking Clarity',
    'comprehension_score': 'Comprehension',
    'conversation_skill_score': 'Conversation Skills',
    'filler_word_score': 'Filler Word Control',
  };

  static List<String> keysForModule(PracticeModule module) =>
      module == PracticeModule.mockInterview
          ? interviewScoreKeys
          : conversationScoreKeys;

  static Map<String, String> titleMapForModule(PracticeModule module) =>
      module == PracticeModule.mockInterview
          ? interviewKeyToMetricTitle
          : conversationKeyToMetricTitle;

  /// Parses any numeric or string-numeric value safely into a 0.0..100.0 double.
  static double? tryParseScore(dynamic raw) {
    if (raw == null) return null;
    double? val;
    if (raw is num) {
      val = raw.toDouble();
    } else if (raw is String) {
      val = double.tryParse(raw.trim());
    }
    if (val == null || val.isNaN || val.isInfinite) return null;
    return val.clamp(0.0, 100.0).toDouble();
  }

  /// Normalizes a flat JSON map into all 11 decimal scores for [module],
  /// defaulting any missing sub-score safely to `overall_score`.
  static Map<String, double> normalizeScores(
    Map<String, dynamic> raw,
    PracticeModule module, {
    double defaultOverall = 75.0,
  }) {
    final overall =
        tryParseScore(raw['overall_score']) ?? defaultOverall.clamp(0.0, 100.0);
    final result = <String, double>{'overall_score': overall};
    for (final key in keysForModule(module)) {
      if (key == 'overall_score') continue;
      result[key] = tryParseScore(raw[key]) ?? overall;
    }
    return result;
  }
}

/// Categorized feedback entry stored in `review_feedback`.
class ReviewFeedbackEntry {
  final int? id;
  final String reviewId;
  final String sessionId;
  final String feedbackType; // 'Strength', 'Improvement', 'Tip'
  final String title;
  final String description;

  const ReviewFeedbackEntry({
    this.id,
    this.reviewId = '',
    this.sessionId = '',
    required this.feedbackType,
    required this.title,
    required this.description,
  });

  static String normalizeFeedbackType(String? raw) {
    final lower = raw?.trim().toLowerCase() ?? '';
    if (lower.startsWith('str')) return 'Strength';
    if (lower.startsWith('imp') || lower.contains('weak')) return 'Improvement';
    if (lower.startsWith('tip') || lower.contains('rec')) return 'Tip';
    return 'Tip';
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'review_id': reviewId,
      'session_id': sessionId,
      'feedback_type': feedbackType,
      'title': title,
      'description': description,
    };
  }

  factory ReviewFeedbackEntry.fromMap(Map<String, dynamic> map) {
    return ReviewFeedbackEntry(
      id: map['id'] as int?,
      reviewId: map['review_id']?.toString() ?? '',
      sessionId: map['session_id']?.toString() ?? '',
      feedbackType: normalizeFeedbackType(map['feedback_type']?.toString()),
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
    );
  }
}

/// Persisted session header record in `sessions`.
class SessionRecord {
  final String id;
  final int userId;
  final String enrollmentNo;
  final PracticeModule module;
  final String title;
  final String status; // 'active', 'completed', 'cancelled'
  final int durationSeconds;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? typeOrTopic;
  final String? roleOrPersonality;
  final String? companyOrStyle;
  final String? difficulty;
  final String? language;
  final String? educationOrGoal;

  const SessionRecord({
    required this.id,
    this.userId = 1,
    required this.enrollmentNo,
    required this.module,
    required this.title,
    required this.status,
    this.durationSeconds = 0,
    required this.startedAt,
    this.endedAt,
    this.typeOrTopic,
    this.roleOrPersonality,
    this.companyOrStyle,
    this.difficulty,
    this.language,
    this.educationOrGoal,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'enrollment_no': enrollmentNo,
      'module': module.name,
      'title': title,
      'status': status,
      'duration_seconds': durationSeconds,
      'started_at': startedAt.millisecondsSinceEpoch,
      'ended_at': endedAt?.millisecondsSinceEpoch,
      'type_or_topic': typeOrTopic,
      'role_or_personality': roleOrPersonality,
      'company_or_style': companyOrStyle,
      'difficulty': difficulty,
      'language': language,
      'education_or_goal': educationOrGoal,
    };
  }

  factory SessionRecord.fromMap(Map<String, dynamic> map) {
    final modName = map['module']?.toString() ?? '';
    final mod = PracticeModule.values.firstWhere(
      (m) => m.name == modName,
      orElse: () => PracticeModule.mockInterview,
    );
    return SessionRecord(
      id: map['id']?.toString() ?? '',
      userId: (map['user_id'] as int?) ?? 1,
      enrollmentNo: map['enrollment_no']?.toString() ?? '',
      module: mod,
      title: map['title']?.toString() ?? '',
      status: map['status']?.toString() ?? 'active',
      durationSeconds: (map['duration_seconds'] as int?) ?? 0,
      startedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['started_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch),
      endedAt: map['ended_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['ended_at'] as int)
          : null,
      typeOrTopic: map['type_or_topic']?.toString(),
      roleOrPersonality: map['role_or_personality']?.toString(),
      companyOrStyle: map['company_or_style']?.toString(),
      difficulty: map['difficulty']?.toString(),
      language: map['language']?.toString(),
      educationOrGoal: map['education_or_goal']?.toString(),
    );
  }
}

class SessionQuestionRecord {
  final String id;
  final String sessionId;
  final int questionIndex;
  final String questionText;
  final DateTime askedAt;

  const SessionQuestionRecord({
    required this.id,
    required this.sessionId,
    required this.questionIndex,
    required this.questionText,
    required this.askedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'session_id': sessionId,
        'question_index': questionIndex,
        'question_text': questionText,
        'asked_at': askedAt.millisecondsSinceEpoch,
      };

  factory SessionQuestionRecord.fromMap(Map<String, dynamic> map) {
    return SessionQuestionRecord(
      id: map['id']?.toString() ?? '',
      sessionId: map['session_id']?.toString() ?? '',
      questionIndex: (map['question_index'] as int?) ?? 1,
      questionText: map['question_text']?.toString() ?? '',
      askedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['asked_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch),
    );
  }
}

class SessionAnswerRecord {
  final String id;
  final String sessionId;
  final String? questionId;
  final String answerText;
  final double responseTimeSeconds;
  final DateTime answeredAt;

  const SessionAnswerRecord({
    required this.id,
    required this.sessionId,
    this.questionId,
    required this.answerText,
    required this.responseTimeSeconds,
    required this.answeredAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'session_id': sessionId,
        'question_id': questionId,
        'answer_text': answerText,
        'response_time_seconds': responseTimeSeconds,
        'answered_at': answeredAt.millisecondsSinceEpoch,
      };

  factory SessionAnswerRecord.fromMap(Map<String, dynamic> map) {
    return SessionAnswerRecord(
      id: map['id']?.toString() ?? '',
      sessionId: map['session_id']?.toString() ?? '',
      questionId: map['question_id']?.toString(),
      answerText: map['answer_text']?.toString() ?? '',
      responseTimeSeconds:
          (map['response_time_seconds'] as num?)?.toDouble() ?? 0.0,
      answeredAt: DateTime.fromMillisecondsSinceEpoch(
          (map['answered_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch),
    );
  }
}

class SessionSkillRecord {
  final int? id;
  final String sessionId;
  final String skillName;
  final String skillCategory; // 'technical' | 'soft'

  const SessionSkillRecord({
    this.id,
    required this.sessionId,
    required this.skillName,
    required this.skillCategory,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'session_id': sessionId,
        'skill_name': skillName,
        'skill_category': skillCategory,
      };

  factory SessionSkillRecord.fromMap(Map<String, dynamic> map) {
    return SessionSkillRecord(
      id: map['id'] as int?,
      sessionId: map['session_id']?.toString() ?? '',
      skillName: map['skill_name']?.toString() ?? '',
      skillCategory: map['skill_category']?.toString() ?? 'technical',
    );
  }
}

class SessionMessageRecord {
  final String id;
  final String sessionId;
  final String role; // 'assistant' | 'user'
  final String content;
  final DateTime createdAt;

  const SessionMessageRecord({
    required this.id,
    required this.sessionId,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'session_id': sessionId,
        'role': role,
        'content': content,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory SessionMessageRecord.fromMap(Map<String, dynamic> map) {
    return SessionMessageRecord(
      id: map['id']?.toString() ?? '',
      sessionId: map['session_id']?.toString() ?? '',
      role: map['role']?.toString() ?? 'user',
      content: map['content']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch),
    );
  }
}

class SessionReviewRecord {
  final String id;
  final String sessionId;
  final PracticeModule module;
  final String summary;
  final Map<String, double> scores;
  final DateTime createdAt;

  const SessionReviewRecord({
    required this.id,
    required this.sessionId,
    required this.module,
    required this.summary,
    required this.scores,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    final normalized = EvaluationScoreColumns.normalizeScores(scores, module);
    final map = <String, dynamic>{
      'id': id,
      'session_id': sessionId,
      'module': module.name,
      'summary': summary,
      'created_at': createdAt.millisecondsSinceEpoch,
    };

    for (final key in EvaluationScoreColumns.interviewScoreKeys) {
      map[key] = normalized[key];
    }
    for (final key in EvaluationScoreColumns.conversationScoreKeys) {
      map[key] = normalized[key];
    }
    return map;
  }

  factory SessionReviewRecord.fromMap(Map<String, dynamic> map) {
    final modName = map['module']?.toString() ?? '';
    final mod = PracticeModule.values.firstWhere(
      (m) => m.name == modName,
      orElse: () => PracticeModule.mockInterview,
    );
    final normalized = EvaluationScoreColumns.normalizeScores(map, mod);
    return SessionReviewRecord(
      id: map['id']?.toString() ?? '',
      sessionId: map['session_id']?.toString() ?? '',
      module: mod,
      summary: map['summary']?.toString() ?? '',
      scores: normalized,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch),
    );
  }
}

/// Aggregated completed session record for student/faculty tracking queries.
class StudentTrackedSessionSummary {
  final SessionRecord session;
  final SessionReviewRecord? review;
  final List<ReviewFeedbackEntry> feedbackItems;

  const StudentTrackedSessionSummary({
    required this.session,
    this.review,
    this.feedbackItems = const [],
  });

  String get status => session.status;
  int get durationSeconds => session.durationSeconds;
  Map<String, double> get scores => review?.scores ?? const {};
}
