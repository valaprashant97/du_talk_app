import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/daos/session_metrics_dao.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/models/chat_session_item.dart';
import '../../../routes/app_routes.dart';
import '../../home/controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../../services/tts_service.dart';
import '../../../services/transcript_evaluator.dart';

class FeedbackMetric {
  final String title;
  final int score;
  final IconData icon;
  final String status;

  const FeedbackMetric({
    required this.title,
    required this.score,
    required this.icon,
    required this.status,
  });

  Map<String, dynamic> toMap({String? sessionId}) {
    final map = <String, dynamic>{
      'title': title,
      'score': score,
      'icon_code_point': icon.codePoint,
      'status': status,
    };
    if (sessionId != null) {
      map['session_id'] = sessionId;
    }
    return map;
  }

  factory FeedbackMetric.fromMap(
    Map<String, dynamic> map, {
    IconData fallbackIcon = Icons.star_outline_rounded,
  }) {
    final title = map['title']?.toString() ?? '';
    return FeedbackMetric(
      title: title,
      score: (map['score'] as int?) ?? 0,
      icon: iconForTitle(title, fallback: fallbackIcon),
      status: map['status']?.toString() ?? '',
    );
  }

  static IconData iconForTitle(
    String title, {
    IconData fallback = Icons.star_outline_rounded,
  }) {
    switch (title.toLowerCase().trim()) {
      case 'confidence':
        return Icons.psychology_outlined;
      case 'communication skills':
        return Icons.forum_outlined;
      case 'answer quality':
        return Icons.star_outline_rounded;
      case 'technical knowledge':
        return Icons.code_rounded;
      case 'problem-solving skills':
        return Icons.lightbulb_outline_rounded;
      case 'answer structure':
        return Icons.account_tree_outlined;
      case 'english fluency':
        return Icons.record_voice_over_outlined;
      case 'professionalism':
        return Icons.work_outline_rounded;
      case 'interview readiness':
        return Icons.check_circle_outline_rounded;
      case 'response relevance':
        return Icons.track_changes_rounded;
      case 'grammar':
        return Icons.spellcheck_rounded;
      case 'vocabulary':
        return Icons.menu_book_rounded;
      case 'pronunciation':
        return Icons.graphic_eq_rounded;
      case 'sentence formation':
        return Icons.format_align_left_rounded;
      case 'speaking clarity':
        return Icons.hearing_rounded;
      case 'comprehension':
        return Icons.insights_rounded;
      case 'conversation skills':
        return Icons.chat_bubble_outline_rounded;
      case 'filler word control':
        return Icons.timelapse_rounded;
      default:
        return fallback;
    }
  }
}

class ReviewFeedbackController extends GetxController {
  final Rx<PracticeModule> currentModule = PracticeModule.mockInterview.obs;
  final RxInt overallScore = 0.obs;
  final RxString overallGrade = ''.obs;
  final RxString performanceSummary = ''.obs;
  final RxString sessionRoleOrTopic = ''.obs;
  final RxString sessionSubtitle = ''.obs;

  final Rxn<DateTime> sessionStartTime = Rxn<DateTime>();
  final Rxn<DateTime> sessionEndTime = Rxn<DateTime>();
  final Rx<Duration> sessionDuration = Duration.zero.obs;

  final RxList<FeedbackMetric> metrics = <FeedbackMetric>[].obs;
  final RxList<String> keyStrengths = <String>[].obs;
  final RxList<String> areasToImprove = <String>[].obs;
  final RxList<String> improvementTips = <String>[].obs;

  String get formattedStartTime =>
      DateTimeUtils.formatTime(sessionStartTime.value);
  String get formattedEndTime =>
      DateTimeUtils.formatTime(sessionEndTime.value);
  String get formattedDuration =>
      DateTimeUtils.formatDurationReadable(sessionDuration.value);
  String get formattedTimeRange =>
      DateTimeUtils.formatTimeRange(sessionStartTime.value, sessionEndTime.value);

  @override
  void onInit() {
    super.onInit();
    loadFeedbackData();
  }

  void loadFeedbackData() {
    SessionController? sessionCtrl;
    if (Get.isRegistered<SessionController>()) {
      sessionCtrl = Get.find<SessionController>();
    }

    ChatSessionItem? passedSession;
    SessionEvaluationResult? passedEvaluation;

    if (Get.arguments is Map) {
      final map = Get.arguments as Map;
      if (map['evaluation'] is SessionEvaluationResult) {
        passedEvaluation = map['evaluation'] as SessionEvaluationResult;
      }
      if (map['session'] is ChatSessionItem) {
        passedSession = map['session'] as ChatSessionItem;
      }
      if (map['startTime'] is DateTime) {
        sessionStartTime.value = map['startTime'] as DateTime;
      }
      if (map['endTime'] is DateTime) {
        sessionEndTime.value = map['endTime'] as DateTime;
      }
      if (map['duration'] is Duration) {
        sessionDuration.value = map['duration'] as Duration;
      }
      if (map['module'] is PracticeModule) {
        currentModule.value = map['module'] as PracticeModule;
      }
    } else if (Get.arguments is ChatSessionItem) {
      passedSession = Get.arguments as ChatSessionItem;
    } else if (Get.arguments is SessionEvaluationResult) {
      passedEvaluation = Get.arguments as SessionEvaluationResult;
    }

    if (passedEvaluation != null) {
      if (passedSession != null) {
        currentModule.value = passedSession.module;
        sessionStartTime.value = passedSession.startTime ?? sessionStartTime.value;
        sessionEndTime.value = passedSession.endTime ?? sessionEndTime.value;
        sessionDuration.value = passedSession.duration;
        sessionRoleOrTopic.value = passedSession.title;
        final isInterview = passedSession.module == PracticeModule.mockInterview;
        sessionSubtitle.value = isInterview
            ? 'Mock Interview • Evaluated • ${passedSession.formattedDuration}'
            : 'English Conversation • Evaluated • ${passedSession.formattedDuration}';
      }
      overallScore.value = passedEvaluation.overallScore;
      overallGrade.value = passedEvaluation.overallGrade;
      performanceSummary.value = passedEvaluation.summary;
      metrics.value = passedEvaluation.metrics;
      keyStrengths.value = passedEvaluation.keyStrengths;
      areasToImprove.value = passedEvaluation.areasToImprove;
      improvementTips.value = passedEvaluation.improvementTips;
      if (passedSession != null) {
        _persistMetrics(passedSession.id);
      }
      return;
    }

    if (passedSession != null) {
      _loadSessionFeedback(passedSession);
      return;
    }

    final now = DateTime.now();
    sessionEndTime.value ??= now;
    sessionStartTime.value ??=
        now.subtract(const Duration(minutes: 14, seconds: 35));
    if (sessionDuration.value == Duration.zero &&
        sessionStartTime.value != null &&
        sessionEndTime.value != null) {
      sessionDuration.value =
          sessionEndTime.value!.difference(sessionStartTime.value!);
    }

    // Determine active module
    PracticeModule module = PracticeModule.mockInterview;
    if (Get.arguments is PracticeModule) {
      module = Get.arguments as PracticeModule;
    } else if (Get.arguments is Map &&
        Get.arguments['module'] is PracticeModule) {
      module = Get.arguments['module'] as PracticeModule;
    } else if (sessionCtrl != null) {
      module = sessionCtrl.selectedModule.value;
    }
    currentModule.value = module;

    if (module == PracticeModule.mockInterview) {
      _loadInterviewFeedback(sessionCtrl);
    } else {
      _loadEnglishConversationFeedback(sessionCtrl);
    }
  }

  /// Manually loads feedback for a given session item.
  void loadSessionFeedback(ChatSessionItem session) {
    _loadSessionFeedback(session);
  }

  /// Persists the currently loaded metrics to SQLite for [sessionId].
  Future<void> persistMetrics(String sessionId) async {
    await _persistMetrics(sessionId);
  }

  void _loadSessionFeedback(ChatSessionItem session) {
    currentModule.value = session.module;
    sessionStartTime.value =
        session.startTime ?? session.updatedAt.subtract(session.duration);
    sessionEndTime.value = session.endTime ?? session.updatedAt;
    sessionDuration.value = session.duration;
    sessionRoleOrTopic.value = session.title;
    overallScore.value = session.sessionScore;
    performanceSummary.value = session.sessionSummary.isNotEmpty
        ? session.sessionSummary
        : (session.module == PracticeModule.mockInterview
            ? 'Structured evaluation for ${session.title}.'
            : 'English conversation evaluation for ${session.title}.');

    final isInterview = session.module == PracticeModule.mockInterview;
    final score = session.sessionScore;

    sessionSubtitle.value = isInterview
        ? 'Mock Interview • Evaluated • ${session.formattedDuration}'
        : 'English Conversation • Evaluated • ${session.formattedDuration}';

    if (isInterview) {
      if (score >= 85) {
        overallGrade.value = 'Ready for Next Round';
      } else if (score >= 75) {
        overallGrade.value = 'Good Potential';
      } else {
        overallGrade.value = 'Needs Preparation';
      }
    } else {
      if (score >= 85) {
        overallGrade.value = 'Fluent & Natural';
      } else if (score >= 75) {
        overallGrade.value = 'Conversational & Clear';
      } else {
        overallGrade.value = 'Developing Fluency';
      }
    }

    String getStatus(int s) {
      if (s >= 88) return 'Excellent';
      if (s >= 80) return 'Strong';
      if (s >= 72) return 'Good';
      return 'Needs Focus';
    }

    if (isInterview) {
      final s1 = (score + 3).clamp(55, 98);
      final s2 = score.clamp(55, 98);
      final s3 = (score + 2).clamp(55, 98);
      final s4 = (score + 1).clamp(55, 98);
      final s5 = (score - 2).clamp(55, 98);
      final s6 = (score - 1).clamp(55, 98);
      final s7 = (score + 2).clamp(55, 98);
      final s8 = (score + 4).clamp(55, 98);
      final s9 = (score - 3).clamp(55, 98);
      final s10 = (score + 1).clamp(55, 98);

      metrics.value = [
        FeedbackMetric(
          title: 'Confidence',
          score: s1,
          icon: FeedbackMetric.iconForTitle('Confidence'),
          status: getStatus(s1),
        ),
        FeedbackMetric(
          title: 'Communication Skills',
          score: s2,
          icon: FeedbackMetric.iconForTitle('Communication Skills'),
          status: getStatus(s2),
        ),
        FeedbackMetric(
          title: 'Answer Quality',
          score: s3,
          icon: FeedbackMetric.iconForTitle('Answer Quality'),
          status: getStatus(s3),
        ),
        FeedbackMetric(
          title: 'Technical Knowledge',
          score: s4,
          icon: FeedbackMetric.iconForTitle('Technical Knowledge'),
          status: getStatus(s4),
        ),
        FeedbackMetric(
          title: 'Problem-Solving Skills',
          score: s5,
          icon: FeedbackMetric.iconForTitle('Problem-Solving Skills'),
          status: getStatus(s5),
        ),
        FeedbackMetric(
          title: 'Answer Structure',
          score: s6,
          icon: FeedbackMetric.iconForTitle('Answer Structure'),
          status: getStatus(s6),
        ),
        FeedbackMetric(
          title: 'English Fluency',
          score: s7,
          icon: FeedbackMetric.iconForTitle('English Fluency'),
          status: getStatus(s7),
        ),
        FeedbackMetric(
          title: 'Professionalism',
          score: s8,
          icon: FeedbackMetric.iconForTitle('Professionalism'),
          status: getStatus(s8),
        ),
        FeedbackMetric(
          title: 'Interview Readiness',
          score: s9,
          icon: FeedbackMetric.iconForTitle('Interview Readiness'),
          status: getStatus(s9),
        ),
        FeedbackMetric(
          title: 'Response Relevance',
          score: s10,
          icon: FeedbackMetric.iconForTitle('Response Relevance'),
          status: getStatus(s10),
        ),
      ];
    } else {
      final s1 = (score + 2).clamp(55, 98);
      final s2 = (score - 1).clamp(55, 98);
      final s3 = (score + 1).clamp(55, 98);
      final s4 = (score + 3).clamp(55, 98);
      final s5 = score.clamp(55, 98);
      final s6 = (score - 2).clamp(55, 98);
      final s7 = (score + 2).clamp(55, 98);
      final s8 = (score + 4).clamp(55, 98);
      final s9 = (score + 1).clamp(55, 98);
      final s10 = (score - 4).clamp(50, 95);

      metrics.value = [
        FeedbackMetric(
          title: 'English Fluency',
          score: s1,
          icon: FeedbackMetric.iconForTitle('English Fluency'),
          status: getStatus(s1),
        ),
        FeedbackMetric(
          title: 'Grammar',
          score: s2,
          icon: FeedbackMetric.iconForTitle('Grammar'),
          status: getStatus(s2),
        ),
        FeedbackMetric(
          title: 'Vocabulary',
          score: s3,
          icon: FeedbackMetric.iconForTitle('Vocabulary'),
          status: getStatus(s3),
        ),
        FeedbackMetric(
          title: 'Pronunciation',
          score: s4,
          icon: FeedbackMetric.iconForTitle('Pronunciation'),
          status: getStatus(s4),
        ),
        FeedbackMetric(
          title: 'Confidence',
          score: s5,
          icon: FeedbackMetric.iconForTitle('Confidence'),
          status: getStatus(s5),
        ),
        FeedbackMetric(
          title: 'Sentence Formation',
          score: s6,
          icon: FeedbackMetric.iconForTitle('Sentence Formation'),
          status: getStatus(s6),
        ),
        FeedbackMetric(
          title: 'Speaking Clarity',
          score: s7,
          icon: FeedbackMetric.iconForTitle('Speaking Clarity'),
          status: getStatus(s7),
        ),
        FeedbackMetric(
          title: 'Comprehension',
          score: s8,
          icon: FeedbackMetric.iconForTitle('Comprehension'),
          status: getStatus(s8),
        ),
        FeedbackMetric(
          title: 'Conversation Skills',
          score: s9,
          icon: FeedbackMetric.iconForTitle('Conversation Skills'),
          status: getStatus(s9),
        ),
        FeedbackMetric(
          title: 'Filler Word Control',
          score: s10,
          icon: FeedbackMetric.iconForTitle('Filler Word Control'),
          status: getStatus(s10),
        ),
      ];
    }

    if (session.sessionStrengths.isNotEmpty) {
      keyStrengths.value = session.sessionStrengths;
    } else {
      keyStrengths.value = isInterview
          ? [
              'Clear and articulate presentation throughout the session.',
              'Good structural organization on core questions.',
              'Maintained steady professional tone throughout.',
            ]
          : [
              'Spoke spontaneously with natural conversational flow.',
              'Good active listening and relevant contextual replies.',
              'Expressive communication matching the session topic.',
            ];
    }

    if (session.sessionAreasToImprove.isNotEmpty) {
      areasToImprove.value = session.sessionAreasToImprove;
    } else {
      areasToImprove.value = isInterview
          ? [
              'Apply the STAR framework more rigorously on complex questions.',
              'Incorporate specific measurable impact into previous project examples.',
            ]
          : [
              'Control verbal fillers by pausing silently when gathering thoughts.',
              'Incorporate advanced descriptive vocabulary.',
            ];
    }

    if (isInterview) {
      improvementTips.value = [
        'Practice timed 2-minute answers with structured STAR framework.',
        'Articulate specific technical trade-offs before choosing an implementation.',
        'Conclude behavioral answers with measurable business impact.',
      ];
    } else {
      improvementTips.value = [
        'Pause intentionally for 2 seconds instead of using verbal filler words.',
        'Read dialogue transcripts out loud for 10 minutes to enhance natural rhythm.',
        'Practice active listening before responding to complex open questions.',
      ];
    }

    _loadOrPersistMetrics(session.id);
  }

  Future<void> _loadOrPersistMetrics(String sessionId) async {
    if (!kIsWeb &&
        Platform.environment.containsKey('FLUTTER_TEST') &&
        !AppDatabase.instance.isInitialized) {
      return;
    }
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final existingMetrics = await AppDatabase.instance.sessionMetricsDao
          .getMetricsBySessionId(sessionId);
      if (existingMetrics.isNotEmpty) {
        metrics.value = existingMetrics
            .map((m) => FeedbackMetric(
                  title: m.title,
                  score: m.score,
                  icon: FeedbackMetric.iconForTitle(
                    m.title,
                    fallback: currentModule.value == PracticeModule.mockInterview
                        ? Icons.psychology_outlined
                        : Icons.record_voice_over_outlined,
                  ),
                  status: m.status,
                ))
            .toList();
      } else {
        await _persistMetrics(sessionId);
      }
    } catch (e) {
      debugPrint('[ReviewFeedbackController] Note loading/persisting metrics: $e');
    }
  }

  Future<void> _persistMetrics(String sessionId) async {
    if (!kIsWeb &&
        Platform.environment.containsKey('FLUTTER_TEST') &&
        !AppDatabase.instance.isInitialized) {
      return;
    }
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final items = metrics.map((m) => SessionMetricItem(
        sessionId: sessionId,
        title: m.title,
        score: m.score,
        iconCodePoint: m.icon.codePoint,
        status: m.status,
      )).toList();
      await AppDatabase.instance.sessionMetricsDao.saveMetrics(sessionId, items);
    } catch (e) {
      debugPrint('[ReviewFeedbackController] Note persisting metrics to SQLite: $e');
    }
  }

  void _loadInterviewFeedback(SessionController? sessionCtrl) {
    final role = sessionCtrl?.targetJobRole.value ?? 'Software Engineer';
    final type = sessionCtrl?.selectedInterviewType.value.label ?? 'Technical';
    final difficulty = sessionCtrl?.mockDifficulty.value ?? DifficultyLevel.intermediate;
    final techSkills = sessionCtrl?.selectedTechnicalSkills.toList() ?? ['Flutter', 'Dart'];
    final softSkills = sessionCtrl?.selectedSoftSkills.toList() ?? ['Communication', 'Problem Solving'];
    final company = sessionCtrl?.targetCompanyController.text.trim() ?? '';

    final companyPart = company.isNotEmpty ? ' • $company' : '';
    sessionRoleOrTopic.value = '$role Interview';
    sessionSubtitle.value = '$type • ${difficulty.label}$companyPart • ${techSkills.join(', ')}';

    final int base = switch (difficulty) {
      DifficultyLevel.beginner => 86,
      DifficultyLevel.intermediate => 82,
      DifficultyLevel.advanced => 77,
    };

    final int techBonus = (techSkills.length > 2) ? 4 : (techSkills.isNotEmpty ? 2 : 0);
    final int commBonus = softSkills.contains('Communication') ? 3 : 0;
    final int problemBonus = softSkills.contains('Problem Solving') ? 4 : 0;
    final int leaderBonus = softSkills.contains('Leadership') ? 3 : 0;

    final confidenceScore = (base + 3).clamp(60, 96);
    final commScore = (base + commBonus).clamp(60, 96);
    final answerQualityScore = (base + 2).clamp(60, 96);
    final techScore = (base + techBonus).clamp(60, 96);
    final problemScore = (base + problemBonus).clamp(60, 96);
    final structureScore = (base + 1).clamp(60, 96);
    final fluencyScore = (base + commBonus - 1).clamp(60, 96);
    final professionalismScore = (base + leaderBonus + 2).clamp(60, 96);
    final readinessScore = (base + 1).clamp(60, 96);
    final relevanceScore = (base + 4).clamp(60, 96);

    final sum = confidenceScore +
        commScore +
        answerQualityScore +
        techScore +
        problemScore +
        structureScore +
        fluencyScore +
        professionalismScore +
        readinessScore +
        relevanceScore;

    overallScore.value = (sum / 10).round();

    if (overallScore.value >= 85) {
      overallGrade.value = 'Ready for Next Round';
      performanceSummary.value =
          'Strong, structured performance demonstrating clear domain expertise in ${techSkills.isNotEmpty ? techSkills.join(' & ') : role} and crisp technical communication.';
    } else if (overallScore.value >= 75) {
      overallGrade.value = 'Good Potential';
      performanceSummary.value =
          'Solid foundational knowledge for $role with good conversational confidence. Fine-tuning architectural edge cases will elevate your responses.';
    } else {
      overallGrade.value = 'Needs Preparation';
      performanceSummary.value =
          'Demonstrated core conceptual awareness, but needs more structured STAR framing and in-depth problem-solving practice.';
    }

    String getStatus(int score) {
      if (score >= 88) return 'Excellent';
      if (score >= 80) return 'Strong';
      if (score >= 72) return 'Good';
      return 'Needs Focus';
    }

    // Exact 10 metrics for Interview mode:
    metrics.value = [
      FeedbackMetric(
        title: 'Confidence',
        score: confidenceScore,
        icon: FeedbackMetric.iconForTitle('Confidence'),
        status: getStatus(confidenceScore),
      ),
      FeedbackMetric(
        title: 'Communication Skills',
        score: commScore,
        icon: FeedbackMetric.iconForTitle('Communication Skills'),
        status: getStatus(commScore),
      ),
      FeedbackMetric(
        title: 'Answer Quality',
        score: answerQualityScore,
        icon: FeedbackMetric.iconForTitle('Answer Quality'),
        status: getStatus(answerQualityScore),
      ),
      FeedbackMetric(
        title: 'Technical Knowledge',
        score: techScore,
        icon: FeedbackMetric.iconForTitle('Technical Knowledge'),
        status: getStatus(techScore),
      ),
      FeedbackMetric(
        title: 'Problem-Solving Skills',
        score: problemScore,
        icon: FeedbackMetric.iconForTitle('Problem-Solving Skills'),
        status: getStatus(problemScore),
      ),
      FeedbackMetric(
        title: 'Answer Structure',
        score: structureScore,
        icon: FeedbackMetric.iconForTitle('Answer Structure'),
        status: getStatus(structureScore),
      ),
      FeedbackMetric(
        title: 'English Fluency',
        score: fluencyScore,
        icon: FeedbackMetric.iconForTitle('English Fluency'),
        status: getStatus(fluencyScore),
      ),
      FeedbackMetric(
        title: 'Professionalism',
        score: professionalismScore,
        icon: FeedbackMetric.iconForTitle('Professionalism'),
        status: getStatus(professionalismScore),
      ),
      FeedbackMetric(
        title: 'Interview Readiness',
        score: readinessScore,
        icon: FeedbackMetric.iconForTitle('Interview Readiness'),
        status: getStatus(readinessScore),
      ),
      FeedbackMetric(
        title: 'Response Relevance',
        score: relevanceScore,
        icon: FeedbackMetric.iconForTitle('Response Relevance'),
        status: getStatus(relevanceScore),
      ),
    ];

    final primaryTech = techSkills.isNotEmpty ? techSkills.join(', ') : 'technical';
    keyStrengths.value = [
      'Clearly articulated core architecture and design concepts in $primaryTech.',
      'Maintained professional composure and steady cadence throughout the $type round.',
      'Effectively broke down questions before delivering structured, relevant answers.',
      'Demonstrated solid problem-solving clarity matching $role expectations.',
    ];

    areasToImprove.value = [
      'Elaborate further on trade-offs and edge-case handling when discussing architectural choices.',
      'Apply the STAR method (Situation, Task, Action, Result) more rigorously on behavioral prompts.',
      'Reduce response length on initial answers to allow the interviewer room for follow-ups.',
    ];

    improvementTips.value = [
      'Practice 2-minute timed responses explaining challenging architectural decisions in $primaryTech.',
      'Prepare 3 tangible impact stories showcasing quantifiable outcomes from past projects.',
      'Conclude complex answers with a concise summary sentence tying back to the original question.',
    ];
  }

  void _loadEnglishConversationFeedback(SessionController? sessionCtrl) {
    final topic = sessionCtrl?.selectedTopic.value ?? 'Daily Life';
    final personality = sessionCtrl?.selectedPersonality.value.label ?? 'Friendly';
    final dialect = sessionCtrl?.selectedDialect.value.label ?? 'English';
    final style = sessionCtrl?.selectedConversationStyle.value.label ?? 'Normal Conversation';
    final difficulty = sessionCtrl?.englishDifficulty.value ?? DifficultyLevel.intermediate;

    sessionRoleOrTopic.value = '$topic Conversation';
    sessionSubtitle.value = '$style • $personality Coach • ${difficulty.label} • $dialect';

    final int base = switch (difficulty) {
      DifficultyLevel.beginner => 87,
      DifficultyLevel.intermediate => 83,
      DifficultyLevel.advanced => 78,
    };

    final int dialectBonus = dialect.toLowerCase().contains('english') ? 2 : 0;

    final fluencyScore = (base + 2).clamp(60, 96);
    final grammarScore = (base - 1).clamp(60, 96);
    final vocabScore = (base + 1).clamp(60, 96);
    final pronunciationScore = (base + dialectBonus).clamp(60, 96);
    final confidenceScore = (base + 3).clamp(60, 96);
    final sentenceFormationScore = (base).clamp(60, 96);
    final clarityScore = (base + 2).clamp(60, 96);
    final comprehensionScore = (base + 4).clamp(60, 96);
    final conversationScore = (base + 2).clamp(60, 96);
    final fillerWordScore = (base - 5).clamp(55, 90);

    final sum = fluencyScore +
        grammarScore +
        vocabScore +
        pronunciationScore +
        confidenceScore +
        sentenceFormationScore +
        clarityScore +
        comprehensionScore +
        conversationScore +
        fillerWordScore;

    overallScore.value = (sum / 10).round();

    if (overallScore.value >= 85) {
      overallGrade.value = 'Fluent & Natural';
      performanceSummary.value =
          'Spoke with great confidence, natural conversational pacing, and strong comprehension on "$topic".';
    } else if (overallScore.value >= 75) {
      overallGrade.value = 'Conversational & Clear';
      performanceSummary.value =
          'Good interactive vocabulary and expressive clarity. Controlling filler words and complex tenses will reach full fluency.';
    } else {
      overallGrade.value = 'Developing Fluency';
      performanceSummary.value =
          'Understands prompts accurately with decent basic vocabulary. Regular conversational practice will improve spontaneous speaking.';
    }

    String getStatus(int score) {
      if (score >= 88) return 'Excellent';
      if (score >= 80) return 'Strong';
      if (score >= 72) return 'Good';
      return 'Needs Focus';
    }

    // Exact 10 metrics for English Conversation mode:
    metrics.value = [
      FeedbackMetric(
        title: 'English Fluency',
        score: fluencyScore,
        icon: FeedbackMetric.iconForTitle('English Fluency'),
        status: getStatus(fluencyScore),
      ),
      FeedbackMetric(
        title: 'Grammar',
        score: grammarScore,
        icon: FeedbackMetric.iconForTitle('Grammar'),
        status: getStatus(grammarScore),
      ),
      FeedbackMetric(
        title: 'Vocabulary',
        score: vocabScore,
        icon: FeedbackMetric.iconForTitle('Vocabulary'),
        status: getStatus(vocabScore),
      ),
      FeedbackMetric(
        title: 'Pronunciation',
        score: pronunciationScore,
        icon: FeedbackMetric.iconForTitle('Pronunciation'),
        status: getStatus(pronunciationScore),
      ),
      FeedbackMetric(
        title: 'Confidence',
        score: confidenceScore,
        icon: FeedbackMetric.iconForTitle('Confidence'),
        status: getStatus(confidenceScore),
      ),
      FeedbackMetric(
        title: 'Sentence Formation',
        score: sentenceFormationScore,
        icon: FeedbackMetric.iconForTitle('Sentence Formation'),
        status: getStatus(sentenceFormationScore),
      ),
      FeedbackMetric(
        title: 'Speaking Clarity',
        score: clarityScore,
        icon: FeedbackMetric.iconForTitle('Speaking Clarity'),
        status: getStatus(clarityScore),
      ),
      FeedbackMetric(
        title: 'Comprehension',
        score: comprehensionScore,
        icon: FeedbackMetric.iconForTitle('Comprehension'),
        status: getStatus(comprehensionScore),
      ),
      FeedbackMetric(
        title: 'Conversation Skills',
        score: conversationScore,
        icon: FeedbackMetric.iconForTitle('Conversation Skills'),
        status: getStatus(conversationScore),
      ),
      FeedbackMetric(
        title: 'Filler Word Control',
        score: fillerWordScore,
        icon: FeedbackMetric.iconForTitle('Filler Word Control'),
        status: getStatus(fillerWordScore),
      ),
    ];

    keyStrengths.value = [
      'Maintained spontaneous conversational momentum while exploring "$topic".',
      'Demonstrated active listening and quick contextual comprehension.',
      'Used natural tone and expressive inflections suitable for $style.',
      'Exhibited healthy conversational confidence without hesitation on common phrases.',
    ];

    areasToImprove.value = [
      'Reduce filler pauses ("um", "like", "actually") during sentence transitions.',
      'Incorporate a wider range of advanced adjectives and transitional adverbs.',
      'Pay attention to subject-verb agreement in complex conditional sentences.',
    ];

    improvementTips.value = [
      'Practice pausing silently instead of using vocal fillers when gathering your thoughts.',
      'Shadow native speaker recordings 10 minutes a day to refine syllable stress and rhythm.',
      'Use the 3-second rule: take a breath, frame the key noun, then begin your sentence smoothly.',
    ];
  }

  void backToHome() {
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    if (Get.isRegistered<SessionController>()) {
      Get.find<SessionController>().isStarting.value = false;
    }
    if (Get.isRegistered<HomeController>()) {
      HomeController.to.activeChatId.value = null;
      HomeController.to.selectedTab.value = SidebarTab.sessions;
    }
    if (Get.key.currentState != null) {
      bool homeFound = false;
      Get.until((route) {
        if (route.settings.name == AppRoutes.home) {
          homeFound = true;
          return true;
        }
        return route.isFirst;
      });
      if (!homeFound && Get.currentRoute != AppRoutes.home) {
        Get.offAllNamed(AppRoutes.home);
      }
    } else {
      Get.offAllNamed(AppRoutes.home);
    }
  }

  void viewSessionChat() {
    if (Get.previousRoute == AppRoutes.interviewSession) {
      Get.back();
    } else {
      Get.toNamed(AppRoutes.interviewSession);
    }
  }

  Color getScoreColor(int score, bool isDark) {
    return isDark ? AppColors.primaryLight : AppColors.primary;
  }
}
