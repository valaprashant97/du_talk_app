import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../routes/app_routes.dart';
import '../../home/controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';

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

    // Extract start and end times if passed via arguments
    if (Get.arguments is Map) {
      final map = Get.arguments as Map;
      if (map['startTime'] is DateTime) {
        sessionStartTime.value = map['startTime'] as DateTime;
      }
      if (map['endTime'] is DateTime) {
        sessionEndTime.value = map['endTime'] as DateTime;
      }
      if (map['duration'] is Duration) {
        sessionDuration.value = map['duration'] as Duration;
      }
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
        icon: Icons.psychology_outlined,
        status: getStatus(confidenceScore),
      ),
      FeedbackMetric(
        title: 'Communication Skills',
        score: commScore,
        icon: Icons.forum_outlined,
        status: getStatus(commScore),
      ),
      FeedbackMetric(
        title: 'Answer Quality',
        score: answerQualityScore,
        icon: Icons.star_outline_rounded,
        status: getStatus(answerQualityScore),
      ),
      FeedbackMetric(
        title: 'Technical Knowledge',
        score: techScore,
        icon: Icons.code_rounded,
        status: getStatus(techScore),
      ),
      FeedbackMetric(
        title: 'Problem-Solving Skills',
        score: problemScore,
        icon: Icons.lightbulb_outline_rounded,
        status: getStatus(problemScore),
      ),
      FeedbackMetric(
        title: 'Answer Structure',
        score: structureScore,
        icon: Icons.account_tree_outlined,
        status: getStatus(structureScore),
      ),
      FeedbackMetric(
        title: 'English Fluency',
        score: fluencyScore,
        icon: Icons.record_voice_over_outlined,
        status: getStatus(fluencyScore),
      ),
      FeedbackMetric(
        title: 'Professionalism',
        score: professionalismScore,
        icon: Icons.work_outline_rounded,
        status: getStatus(professionalismScore),
      ),
      FeedbackMetric(
        title: 'Interview Readiness',
        score: readinessScore,
        icon: Icons.check_circle_outline_rounded,
        status: getStatus(readinessScore),
      ),
      FeedbackMetric(
        title: 'Response Relevance',
        score: relevanceScore,
        icon: Icons.track_changes_rounded,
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
        icon: Icons.record_voice_over_outlined,
        status: getStatus(fluencyScore),
      ),
      FeedbackMetric(
        title: 'Grammar',
        score: grammarScore,
        icon: Icons.spellcheck_rounded,
        status: getStatus(grammarScore),
      ),
      FeedbackMetric(
        title: 'Vocabulary',
        score: vocabScore,
        icon: Icons.menu_book_rounded,
        status: getStatus(vocabScore),
      ),
      FeedbackMetric(
        title: 'Pronunciation',
        score: pronunciationScore,
        icon: Icons.graphic_eq_rounded,
        status: getStatus(pronunciationScore),
      ),
      FeedbackMetric(
        title: 'Confidence',
        score: confidenceScore,
        icon: Icons.psychology_outlined,
        status: getStatus(confidenceScore),
      ),
      FeedbackMetric(
        title: 'Sentence Formation',
        score: sentenceFormationScore,
        icon: Icons.format_align_left_rounded,
        status: getStatus(sentenceFormationScore),
      ),
      FeedbackMetric(
        title: 'Speaking Clarity',
        score: clarityScore,
        icon: Icons.hearing_rounded,
        status: getStatus(clarityScore),
      ),
      FeedbackMetric(
        title: 'Comprehension',
        score: comprehensionScore,
        icon: Icons.insights_rounded,
        status: getStatus(comprehensionScore),
      ),
      FeedbackMetric(
        title: 'Conversation Skills',
        score: conversationScore,
        icon: Icons.chat_bubble_outline_rounded,
        status: getStatus(conversationScore),
      ),
      FeedbackMetric(
        title: 'Filler Word Control',
        score: fillerWordScore,
        icon: Icons.timelapse_rounded,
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
    if (Get.isRegistered<HomeController>()) {
      HomeController.to.changeTab(SidebarTab.sessions);
    }
    Get.offAllNamed(AppRoutes.home);
  }

  void viewSessionChat() {
    if (Get.previousRoute == AppRoutes.interviewSession) {
      Get.back();
    } else {
      Get.toNamed(AppRoutes.interviewSession);
    }
  }

  Color getScoreColor(int score, bool isDark) {
    if (score >= 82) return AppColors.success;
    if (score >= 74) {
      return isDark ? AppColors.primaryLight : AppColors.primary;
    }
    return AppColors.warning;
  }
}
