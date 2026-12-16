import 'dart:math' as math;
import '../ai/ai_client.dart';
import '../ai/configs/english_config.dart';
import '../ai/configs/interview_config.dart';
import '../ai/memory/english_memory.dart';
import '../ai/memory/interview_memory.dart';
import '../ai/prompts/english_prompt_builder.dart';
import '../ai/prompts/interview_prompt_builder.dart';
import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import 'transcript_evaluator.dart' show TranscriptTextSummary;

/// Stages of a structured mock interview controlled in code.
enum InterviewStage {
  greetingIntro,
  warmUp,
  coreQuestion,
  followUp,
  closing;

  String get label {
    switch (this) {
      case InterviewStage.greetingIntro:
        return 'Greeting & Intro';
      case InterviewStage.warmUp:
        return 'Warm-up';
      case InterviewStage.coreQuestion:
        return 'Core Question';
      case InterviewStage.followUp:
        return 'Follow-up';
      case InterviewStage.closing:
        return 'Closing';
    }
  }
}

/// Snapshot of code-controlled interview progression for a single AI turn.
class InterviewFlowState {
  final InterviewStage stage;
  final int currentQuestionNumber;
  final int totalQuestions;
  final String focusTopic;
  final int followUpIndex;
  final String stageDirective;

  const InterviewFlowState({
    required this.stage,
    required this.currentQuestionNumber,
    required this.totalQuestions,
    required this.focusTopic,
    required this.followUpIndex,
    required this.stageDirective,
  });
}

/// Centralized prompt defaults and backward-compatible facade delegating to
/// [InterviewPromptBuilder] and [EnglishPromptBuilder].
class PromptTemplates {
  PromptTemplates._();

  // --- Model & Token Optimization Defaults ---
  static const String defaultInterviewerName = 'Alex';
  static const int conversationMaxTokens = 160;
  static const double conversationTemperature = 0.65;
  static const double evaluationTemperature = 0.2;
  static const int evaluationMaxTokens = 1000;
  static const int ollamaNumCtx = AiClient.ollamaNumCtx;
  static const String ollamaKeepAlive = AiClient.ollamaKeepAlive;
  static const int recentHistoryMessageLimit = 14;

  static const List<String> conversationStopSequences = [
    'Candidate:',
    'User:',
    'Learner:',
    'Interviewer:',
    'Partner:',
    '\n\n',
  ];

  static const String placeholderRetryInstruction =
      'Reply again with no placeholders, brackets or emojis, in 1-3 short spoken sentences.';

  static const String connectionTestPrompt =
      'Reply with "DuTalk is ready." in 4 words.';

  /// Live OpenRouter free fallback priority list used when a `:free` model hits 429/rate limits.
  static const List<String> openRouterFreeFallbacks =
      AiClient.openRouterFreeFallbacks;

  /// Legacy list referenced by tests verifying empty STT does NOT emit canned replies.
  static const List<String> emptySttCannedReplies = [
    "Sorry, I didn't catch that. Could you please say that again?",
    "I couldn't hear you clearly. Please try speaking again.",
  ];

  /// Estimates token count conservatively for prompt budget checks.
  static int estimateTokenCount(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    final words =
        trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final byWords = (words * 1.32).ceil();
    final byChars = (trimmed.length / 4.0).ceil();
    return math.max(byWords, byChars);
  }

  static bool isSmallLocalModel(String modelName) {
    final normalized = modelName.trim().toLowerCase();
    if (normalized.isEmpty) return false;

    final sizeMatch = RegExp(
      r'(?::|[-_ /])(\d+(?:\.\d+)?)b(?=$|[^a-z0-9])',
      caseSensitive: false,
    ).firstMatch(normalized);
    if (sizeMatch != null) {
      final sizeB = double.tryParse(sizeMatch.group(1)!);
      if (sizeB != null) return sizeB <= 3.0;
    }

    final baseName = normalized.split(':').first;
    return baseName == 'llama3.2' ||
        baseName == 'tinyllama' ||
        baseName == 'smollm' ||
        baseName == 'smollm2' ||
        baseName == 'orca-mini';
  }

  static String _cleanField(String? value) => sanitizePromptField(value);

  static String resolveCandidateName(String? rawProfileName) =>
      resolveStudentName(rawProfileName);

  static String resolveCompanyName(String? rawCompany) =>
      _cleanField(rawCompany);

  // --- Option Mapping Delegations ---

  static String mapDifficultyForInterview(DifficultyLevel level) =>
      InterviewPromptBuilder.mapDifficultyBehavior(level);

  static String mapInterviewTypeFocus(
    InterviewType type, {
    String? customLabel,
  }) =>
      InterviewPromptBuilder.mapInterviewTypeBehavior(type);

  static String mapDifficultyForEnglish(DifficultyLevel level) =>
      EnglishPromptBuilder.mapLevelBehavior(level);

  static String mapPersonalityInstruction(AiPersonality personality) =>
      EnglishPromptBuilder.mapPersonalityBehavior(personality);

  static String mapDialectInstruction(LanguageDialect dialect) =>
      EnglishPromptBuilder.mapDialectLanguage(dialect);

  static String mapCorrectionInstruction(CorrectionMode mode) =>
      EnglishPromptBuilder.mapCorrectionBehavior(mode);

  static String mapConversationStyleInstruction(ConversationStyle style) =>
      EnglishPromptBuilder.mapStyleBehavior(style);

  static String mapResponseStyleInstruction(AiResponseStyle style) =>
      EnglishPromptBuilder.mapResponseStyleBehavior(style);

  // --- Interview Stage Tracking ---

  static InterviewFlowState computeInterviewFlowState({
    required int aiTurnCount,
    int totalTarget = 8,
    InterviewType interviewType = InterviewType.technical,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
  }) {
    final safeTarget = totalTarget.clamp(6, 10);
    final nextNumber = math.min(safeTarget, aiTurnCount + 1);

    if (aiTurnCount <= 0) {
      return InterviewFlowState(
        stage: InterviewStage.greetingIntro,
        currentQuestionNumber: 1,
        totalQuestions: safeTarget,
        focusTopic: 'Introduction',
        followUpIndex: 0,
        stageDirective:
            'Stage 1/$safeTarget (Greeting): Greet briefly and ask a warm opening question.',
      );
    }

    if (aiTurnCount == 1) {
      final warmupFocus = technicalSkills.isNotEmpty
          ? _cleanField(technicalSkills.first)
          : (softSkills.isNotEmpty ? _cleanField(softSkills.first) : 'background');
      return InterviewFlowState(
        stage: InterviewStage.warmUp,
        currentQuestionNumber: nextNumber,
        totalQuestions: safeTarget,
        focusTopic: warmupFocus,
        followUpIndex: 0,
        stageDirective:
            'Stage $nextNumber/$safeTarget (Background on $warmupFocus): React to their answer and ask about their relevant background.',
      );
    }

    if (aiTurnCount >= safeTarget - 1) {
      return InterviewFlowState(
        stage: InterviewStage.closing,
        currentQuestionNumber: safeTarget,
        totalQuestions: safeTarget,
        focusTopic: 'Closing',
        followUpIndex: 0,
        stageDirective:
            'Stage $safeTarget/$safeTarget (Closing): Wrap up politely and invite any final thoughts.',
      );
    }

    final topics = <String>[];
    if (interviewType == InterviewType.hr ||
        interviewType == InterviewType.nonTechnical) {
      topics.addAll(softSkills.map(_cleanField).where((s) => s.isNotEmpty));
      topics.addAll(technicalSkills.map(_cleanField).where((s) => s.isNotEmpty));
    } else {
      topics.addAll(technicalSkills.map(_cleanField).where((s) => s.isNotEmpty));
      topics.addAll(softSkills.map(_cleanField).where((s) => s.isNotEmpty));
    }
    if (topics.isEmpty) {
      topics.addAll(switch (interviewType) {
        InterviewType.hr => const ['Motivation', 'Teamwork', 'Strengths'],
        InterviewType.nonTechnical =>
          const ['Problem Solving', 'Teamwork', 'Adaptability'],
        InterviewType.internshipPlacement =>
          const ['Projects', 'Fundamentals', 'Teamwork'],
        InterviewType.technical =>
          const ['Core Architecture', 'Debugging', 'System Trade-offs'],
      });
    }

    final coreStep = aiTurnCount - 2;
    final topicIndex = (coreStep ~/ 2) % topics.length;
    final topic = topics[topicIndex];
    final isFollowUp = coreStep.isOdd;

    return InterviewFlowState(
      stage: isFollowUp ? InterviewStage.followUp : InterviewStage.coreQuestion,
      currentQuestionNumber: nextNumber,
      totalQuestions: safeTarget,
      focusTopic: topic,
      followUpIndex: isFollowUp ? 1 : 0,
      stageDirective: isFollowUp
          ? 'Stage $nextNumber/$safeTarget (Follow-up on $topic): Probe deeper based on their previous answer.'
          : 'Stage $nextNumber/$safeTarget (Core topic: $topic): Ask 1 focused question about $topic.',
    );
  }

  // --- System Prompt Builders ---

  static String buildMockInterviewSystemPrompt({
    required String role,
    String? education,
    InterviewType interviewType = InterviewType.technical,
    String? interviewTypeLabelOverride,
    String? targetCompany,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
    String? candidateName,
    String interviewerName = defaultInterviewerName,
    bool includeSmallModelExample = false,
    String? stageDirective,
  }) {
    final config = InterviewConfig(
      candidateName: candidateName,
      education: education,
      interviewType: interviewType,
      jobRole: role,
      targetCompany: targetCompany,
      technicalSkills: technicalSkills,
      softSkills: softSkills,
      difficulty: difficulty,
    );
    final memory = InterviewMemory(config);
    return const InterviewPromptBuilder().buildSystemPrompt(config, memory);
  }

  static String buildEnglishConversationSystemPrompt({
    required String topic,
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
    AiPersonality personality = AiPersonality.friendly,
    LanguageDialect dialect = LanguageDialect.english,
    CorrectionMode correctionMode = CorrectionMode.importantMistakes,
    ConversationStyle conversationStyle = ConversationStyle.normal,
    AiResponseStyle responseStyle = AiResponseStyle.natural,
    String? candidateName,
    bool includeSmallModelExample = false,
  }) {
    final config = EnglishConfig(
      learnerName: candidateName,
      topic: topic,
      personality: personality,
      dialect: dialect,
      correctionMode: correctionMode,
      conversationStyle: conversationStyle,
      responseStyle: responseStyle,
      difficulty: difficulty,
    );
    final memory = EnglishMemory(config);
    return const EnglishPromptBuilder().buildSystemPrompt(config, memory);
  }

  static String buildInitialUserTrigger({
    required PracticeModule module,
    String? role,
    String? topic,
    String? targetCompany,
    String? candidateName,
  }) {
    if (module == PracticeModule.mockInterview) {
      final cfg = InterviewConfig(
        candidateName: candidateName,
        jobRole: role,
        targetCompany: targetCompany,
      );
      return const InterviewPromptBuilder().buildOpeningTrigger(cfg);
    }
    final cfg = EnglishConfig(
      learnerName: candidateName,
      topic: topic,
    );
    return const EnglishPromptBuilder().buildOpeningTrigger(cfg);
  }

  // --- Rolling Window & Rule-Based History Summarizer ---

  static List<Map<String, String>> buildConversationMessages({
    required List<TranscriptMessage> transcriptHistory,
    required String currentUserInput,
    int recentLimit = recentHistoryMessageLimit,
  }) {
    final cleanedHistory =
        transcriptHistory.where((m) => m.text.trim().isNotEmpty).toList();

    final historyWithoutCurrent = (cleanedHistory.isNotEmpty &&
            !cleanedHistory.last.isAi &&
            cleanedHistory.last.text.trim() == currentUserInput.trim())
        ? cleanedHistory.sublist(0, cleanedHistory.length - 1)
        : cleanedHistory;

    final messages = <Map<String, String>>[];

    final sliceStart = historyWithoutCurrent.length > recentLimit
        ? historyWithoutCurrent.length - recentLimit
        : 0;
    if (sliceStart > 0) {
      final older = historyWithoutCurrent.sublist(0, sliceStart);
      final summary = summarizeOlderTurnsLocally(older);
      if (summary.isNotEmpty) {
        messages.add({'role': 'system', 'content': summary});
      }
    }

    for (final item in historyWithoutCurrent.sublist(sliceStart)) {
      messages.add({
        'role': item.isAi ? 'assistant' : 'user',
        'content': _cleanField(item.text),
      });
    }

    messages.add({
      'role': 'user',
      'content': _cleanField(currentUserInput),
    });

    return messages;
  }

  static String summarizeOlderTurnsLocally(List<TranscriptMessage> olderTurns) {
    if (olderTurns.isEmpty) return '';

    final aiQuestions = <String>[];
    final userHighlights = <String>[];

    for (final msg in olderTurns) {
      final clean = _cleanField(msg.text);
      if (clean.isEmpty) continue;
      if (msg.isAi) {
        final qMatch = RegExp(r'[^.?!]*\?').firstMatch(clean);
        final snippet = (qMatch?.group(0) ?? clean).trim();
        aiQuestions.add(_truncateWords(snippet, 10));
      } else {
        userHighlights.add(_truncateWords(clean, 12));
      }
    }

    final parts = <String>[];
    if (aiQuestions.isNotEmpty) {
      parts.add('Asked earlier: ${aiQuestions.take(3).join("; ")}.');
    }
    if (userHighlights.isNotEmpty) {
      parts.add('User shared: ${userHighlights.take(3).join("; ")}.');
    }
    return parts.join(' ').trim();
  }

  static String _truncateWords(String text, int maxWords) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length <= maxWords) return text;
    return words.take(maxWords).join(' ');
  }

  // --- Repeat Request Detection & Local Simplification ---

  static bool isRepeatRequest(String userInput) {
    final norm = userInput
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z0-9'\s]"), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (norm.isEmpty) return false;

    const exactPhrases = {
      'repeat',
      'repeat please',
      'please repeat',
      'repeat that',
      'repeat the question',
      'say again',
      'say that again',
      'please say again',
      'can you repeat',
      'can you repeat that',
      'could you repeat',
      'could you repeat that',
      'can you say that again',
      'could you say that again',
      'come again',
      'pardon',
      'sorry',
      'what did you say',
      'i did not understand',
      "i didn't understand",
      'did not understand',
      "didn't understand",
      'i do not understand',
      "i don't understand",
      "i didn't catch that",
      'i did not catch that',
    };

    if (exactPhrases.contains(norm)) return true;

    return norm.contains('say that again') ||
        norm.contains('repeat the question') ||
        norm.contains('did not understand') ||
        norm.contains("didn't understand") ||
        norm.contains("don't understand") ||
        norm.contains("didn't catch that");
  }

  static String buildSimplifiedRepeatReply(
    String lastAiMessage, {
    required String userInput,
  }) {
    final lowerUser = userInput.toLowerCase();
    final didNotUnderstand = lowerUser.contains('understand');

    final cleanLast = _cleanField(lastAiMessage);
    final qMatches = RegExp(r'[^.?!]*\?').allMatches(cleanLast).toList();
    var coreQuestion =
        qMatches.isNotEmpty ? qMatches.last.group(0)!.trim() : cleanLast;

    coreQuestion = coreQuestion
        .replaceFirst(
          RegExp(
            r'^(?:could|would) you (?:please )?(?:tell me|explain|describe)\s+',
            caseSensitive: false,
          ),
          'Please explain ',
        )
        .replaceFirst(
          RegExp(
            r'^(?:can|could|would) you (?:please )?walk me through\s+',
            caseSensitive: false,
          ),
          'Please explain ',
        )
        .replaceFirst(
          RegExp(r'^tell me a little about\s+', caseSensitive: false),
          'Tell me about ',
        )
        .trim();

    if (coreQuestion.isEmpty) {
      return 'Sure. Please share your answer whenever you are ready.';
    }

    coreQuestion = coreQuestion[0].toUpperCase() + coreQuestion.substring(1);

    final prefix =
        didNotUnderstand ? 'Let me ask simply.' : 'Sure, here it is again.';
    return '$prefix $coreQuestion';
  }

  // --- End-of-Session Evaluation Prompt ---

  static ({String systemPrompt, String userPrompt}) buildEvaluationPrompts({
    required PracticeModule module,
    required List<TranscriptMessage> transcriptHistory,
    required TranscriptTextSummary textSummary,
    String? role,
    String? topic,
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
    String? targetCompany,
  }) {
    if (module == PracticeModule.mockInterview) {
      final cfg = InterviewConfig(
        jobRole: role,
        targetCompany: targetCompany,
        difficulty: difficulty,
        technicalSkills: technicalSkills,
        softSkills: softSkills,
      );
      final mem = InterviewMemory(cfg)..loadFromTranscript(transcriptHistory);
      return const InterviewPromptBuilder().buildFeedbackReportPrompts(
        config: cfg,
        memory: mem,
        transcriptHistory: transcriptHistory,
        textSummary: textSummary,
      );
    }

    final cfg = EnglishConfig(
      topic: topic,
      difficulty: difficulty,
    );
    return const EnglishPromptBuilder().buildFeedbackReportPrompts(
      config: cfg,
      transcriptHistory: transcriptHistory,
      textSummary: textSummary,
    );
  }
}
