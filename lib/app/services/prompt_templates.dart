import 'dart:math' as math;
import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import 'transcript_evaluator.dart' show SpeakingMetricsSummary;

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

/// Centralized prompt templates, model parameters, option mappings,
/// rolling summary builder, and deterministic interview flow controls.
///
/// All LLM prompts in DuTalk live in this single file for easy tuning.
class PromptTemplates {
  PromptTemplates._();

  // --- Model & Token Optimization Defaults ---
  static const String defaultInterviewerName = 'Alex';
  static const int conversationMaxTokens = 75;
  static const double conversationTemperature = 0.65;
  static const double evaluationTemperature = 0.2;
  static const int evaluationMaxTokens = 650;
  static const int ollamaNumCtx = 2048;
  static const String ollamaKeepAlive = '10m';
  static const int recentHistoryMessageLimit = 6;

  static const List<String> conversationStopSequences = [
    'Candidate:',
    'User:',
    'Learner:',
    '\n\n',
  ];

  static const String placeholderRetryInstruction =
      'Reply again with no placeholders, brackets or emojis, in 1-2 sentences.';

  static const String connectionTestPrompt =
      'Reply with "DuTalk is ready." in 4 words.';

  /// OpenRouter free model fallback priority list used when a `:free` model hits 429/rate limits.
  static const List<String> openRouterFreeFallbacks = [
    'google/gemma-4-26b-a4b-it:free',
    'google/gemma-4-31b-it:free',
    'meta-llama/llama-3.3-70b-instruct:free',
    'meta-llama/llama-3.1-8b-instruct:free',
    'openrouter/free',
  ];

  /// Canned spoken lines when STT returns empty or low-confidence output.
  static const List<String> emptySttCannedReplies = [
    "Sorry, I didn't catch that. Could you please say that again?",
    "I couldn't hear you clearly. Please try speaking again.",
  ];

  // --- Few-shot examples strictly under 60 tokens for small local models (<= 3B) ---
  static const String _smallModelInterviewExample =
      'Example:\n'
      'Candidate: I built a Flutter app with GetX for state management.\n'
      'Interviewer: Got it. Why did you choose GetX over Bloc for that app?';

  static const String _smallModelConversationExample =
      'Example:\n'
      'Learner: Yesterday I go to market with my friend.\n'
      'Partner: Just a small tip, we say I went to the market. What did you buy there?';

  /// Estimates token count conservatively for prompt budget checks.
  static int estimateTokenCount(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    final words = trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final byWords = (words * 1.32).ceil();
    final byChars = (trimmed.length / 4.0).ceil();
    return math.max(byWords, byChars);
  }

  /// Detects whether a local Ollama model is small (3B parameters or fewer)
  /// so a compact few-shot example can be included.
  static bool isSmallLocalModel(String modelName) {
    final normalized = modelName.trim().toLowerCase();
    if (normalized.isEmpty) return false;

    // Explicit parameter size in tag/name (e.g., 0.5b, 1b, 1.5b, 2b, 3b, 4b, 9b, 27b)
    final sizeMatch = RegExp(
      r'(?::|[-_ /])(\d+(?:\.\d+)?)b(?=$|[^a-z0-9])',
      caseSensitive: false,
    ).firstMatch(normalized);
    if (sizeMatch != null) {
      final sizeB = double.tryParse(sizeMatch.group(1)!);
      if (sizeB != null) {
        return sizeB <= 3.0;
      }
    }

    // Known <= 3B untagged Ollama model names
    final baseName = normalized.split(':').first;
    if (baseName == 'llama3.2' ||
        baseName == 'tinyllama' ||
        baseName == 'smollm' ||
        baseName == 'smollm2' ||
        baseName == 'orca-mini') {
      return true;
    }

    return false;
  }

  /// Sanitizes template input values so `{`, `}`, `[`, `]` never enter a prompt.
  static String _cleanField(String? value) {
    if (value == null) return '';
    return value
        .replaceAll(RegExp(r'[\{\}\[\]<>]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Resolves a candidate's display name from profile; returns empty if unset/default.
  static String resolveCandidateName(String? rawProfileName) {
    final clean = _cleanField(rawProfileName);
    if (clean.isEmpty) return '';
    final lower = clean.toLowerCase();
    if (lower == 'student user' ||
        lower == 'not set' ||
        lower == 'not specified' ||
        lower == '-') {
      return '';
    }
    return clean;
  }

  /// Resolves optional company name, defaulting to `'our company'`.
  static String resolveCompanyName(String? rawCompany) {
    final clean = _cleanField(rawCompany);
    return clean.isEmpty ? 'our company' : clean;
  }

  // --- Option Mapping Helpers (1 short sentence per option) ---

  static String mapDifficultyForInterview(DifficultyLevel level) {
    switch (level) {
      case DifficultyLevel.beginner:
        return 'Ask basic concepts.';
      case DifficultyLevel.intermediate:
        return 'Ask practical scenarios.';
      case DifficultyLevel.advanced:
        return 'Ask design, trade-offs, and edge cases.';
    }
  }

  static String mapInterviewTypeFocus(
    InterviewType type, {
    String? customLabel,
  }) {
    final labelLower = _cleanField(customLabel).toLowerCase();
    if (labelLower.contains('behavioral') || labelLower.contains('behavioural')) {
      return 'Behavioral STAR-style questions.';
    }
    switch (type) {
      case InterviewType.technical:
        return 'Concepts and problem-solving in the selected stack.';
      case InterviewType.hr:
        return 'Motivation, strengths, teamwork, and goals.';
      case InterviewType.nonTechnical:
        return 'Behavioral STAR-style questions.';
      case InterviewType.internshipPlacement:
        return 'Fundamentals, projects, and STAR behavior.';
    }
  }

  static String mapDifficultyForEnglish(DifficultyLevel level) {
    switch (level) {
      case DifficultyLevel.beginner:
        return 'Use simple words and short sentences.';
      case DifficultyLevel.intermediate:
        return 'Use natural everyday English.';
      case DifficultyLevel.advanced:
        return 'Use rich vocabulary and natural idioms.';
    }
  }

  static String mapPersonalityInstruction(AiPersonality personality) {
    switch (personality) {
      case AiPersonality.friendly:
        return 'Be warm and encouraging.';
      case AiPersonality.professional:
        return 'Be polite and articulate.';
      case AiPersonality.teacher:
        return 'Be patient and clear like a coach.';
      case AiPersonality.casual:
        return 'Be relaxed like a close friend.';
      case AiPersonality.motivational:
        return 'Be upbeat and confidence-boosting.';
    }
  }

  static String mapDialectInstruction(LanguageDialect dialect) {
    switch (dialect) {
      case LanguageDialect.english:
        return 'Speak in standard English.';
      case LanguageDialect.hinglish:
        return 'Speak mostly English with light Hinglish only if natural.';
      case LanguageDialect.gujaratiEnglish:
        return 'Speak mostly English with simple phrasing.';
    }
  }

  static String mapCorrectionInstruction(CorrectionMode mode) {
    switch (mode) {
      case CorrectionMode.everyMistake:
        return 'Fix any clear grammar slip briefly: Just a small tip, we say X instead of Y.';
      case CorrectionMode.importantMistakes:
        return 'Correct only mistakes that hurt meaning: Just a small tip, we say X instead of Y.';
      case CorrectionMode.feedbackLater:
        return 'Do not correct mistakes now; keep the chat flowing.';
    }
  }

  static String mapConversationStyleInstruction(ConversationStyle style) {
    switch (style) {
      case ConversationStyle.normal:
        return 'Keep a natural daily chat.';
      case ConversationStyle.askQuestions:
        return 'Lead with engaging questions.';
      case ConversationStyle.debate:
        return 'Take a polite opposite view.';
      case ConversationStyle.rolePlay:
        return 'Stay in a realistic role-play.';
      case ConversationStyle.storytelling:
        return 'Build a shared story step by step.';
      case ConversationStyle.situationBased:
        return 'Practice a real-life situation step by step.';
    }
  }

  static String mapResponseStyleInstruction(AiResponseStyle style) {
    switch (style) {
      case AiResponseStyle.shortSimple:
        return 'Keep replies extra short and simple.';
      case AiResponseStyle.natural:
        return 'Keep replies natural and spoken.';
      case AiResponseStyle.detailed:
        return 'Give two crisp sentences before one question.';
      case AiResponseStyle.professional:
        return 'Use polite workplace phrasing.';
    }
  }

  // --- Interview Stage Tracking (controlled in code) ---

  /// Computes the current mock interview stage and 1-line turn directive
  /// from [aiTurnCount] (how many AI turns already happened) and [totalTarget].
  static InterviewFlowState computeInterviewFlowState({
    required int aiTurnCount,
    int totalTarget = 8,
    InterviewType interviewType = InterviewType.technical,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
  }) {
    final safeTarget = totalTarget.clamp(6, 8);
    final nextNumber = math.min(safeTarget, aiTurnCount + 1);

    if (aiTurnCount <= 0) {
      return InterviewFlowState(
        stage: InterviewStage.greetingIntro,
        currentQuestionNumber: 1,
        totalQuestions: safeTarget,
        focusTopic: 'Introduction',
        followUpIndex: 0,
        stageDirective:
            'Stage 1/$safeTarget (Greeting): Greet briefly and ask the candidate to introduce themselves.',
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
            'Stage $nextNumber/$safeTarget (Warm-up on $warmupFocus): React briefly to their intro, then ask 1 simple warm-up question.',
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
            'Stage $safeTarget/$safeTarget (Closing): React briefly, then ask 1 polite closing question.',
      );
    }

    // Core topics pool ordered by interview type & selected skills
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
        InterviewType.nonTechnical => const ['Problem Solving', 'Teamwork', 'Adaptability'],
        InterviewType.internshipPlacement => const ['Projects', 'Fundamentals', 'Teamwork'],
        InterviewType.technical => const ['Core Architecture', 'Debugging', 'System Trade-offs'],
      });
    }

    // Alternate core question and 1 follow-up per core topic
    final coreStep = aiTurnCount - 2; // 0-based after warm-up
    final topicIndex = (coreStep ~/ 2) % topics.length;
    final topic = topics[topicIndex];
    final isFollowUp = coreStep.isOdd;

    if (isFollowUp) {
      return InterviewFlowState(
        stage: InterviewStage.followUp,
        currentQuestionNumber: nextNumber,
        totalQuestions: safeTarget,
        focusTopic: topic,
        followUpIndex: 1,
        stageDirective:
            'Stage $nextNumber/$safeTarget (Follow-up on $topic): React briefly, then ask 1 deeper follow-up on their last answer.',
      );
    }

    return InterviewFlowState(
      stage: InterviewStage.coreQuestion,
      currentQuestionNumber: nextNumber,
      totalQuestions: safeTarget,
      focusTopic: topic,
      followUpIndex: 0,
      stageDirective:
          'Stage $nextNumber/$safeTarget (Core topic: $topic): React briefly, then ask 1 new question about $topic.',
    );
  }

  // --- System Prompt Builders (< 150 tokens base) ---

  /// Builds the concise, placeholder-free Mock Interview system prompt.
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
    final cleanInterviewer = _cleanField(interviewerName).isNotEmpty
        ? _cleanField(interviewerName)
        : defaultInterviewerName;
    final cleanRole = _cleanField(role).isNotEmpty
        ? _cleanField(role)
        : 'Software Engineer';
    final company = resolveCompanyName(targetCompany);
    final cleanCandidate = resolveCandidateName(candidateName);
    final cleanEdu = _cleanField(education);
    final hasValidEdu = cleanEdu.isNotEmpty &&
        cleanEdu.toLowerCase() != 'not specified' &&
        cleanEdu != '-';
    final typeLabel = _cleanField(interviewTypeLabelOverride).isNotEmpty
        ? _cleanField(interviewTypeLabelOverride)
        : interviewType.label;

    final cleanTech = technicalSkills
        .map(_cleanField)
        .where((s) => s.isNotEmpty)
        .take(4)
        .toList();
    final cleanSoft = softSkills
        .map(_cleanField)
        .where((s) => s.isNotEmpty)
        .take(3)
        .toList();

    final intro = StringBuffer(
      'You are $cleanInterviewer at $company for ${difficulty.label} $typeLabel $cleanRole.',
    );
    if (cleanCandidate.isNotEmpty) {
      intro.write(' Candidate: $cleanCandidate.');
    }
    if (hasValidEdu) {
      intro.write(' Ed: $cleanEdu.');
    }
    if (cleanTech.isNotEmpty) {
      intro.write(' Tech: ${cleanTech.join(", ")}.');
    }
    if (cleanSoft.isNotEmpty) {
      intro.write(' Soft: ${cleanSoft.join(", ")}.');
    }

    final diffRule = mapDifficultyForInterview(difficulty);
    final focusRule = mapInterviewTypeFocus(
      interviewType,
      customLabel: interviewTypeLabelOverride,
    );

    final buffer = StringBuffer()
      ..writeln(intro.toString())
      ..writeln('Rules:')
      ..writeln('- Plain spoken English, max 2 short sentences: brief reaction, 1 question.')
      ..writeln('- 1 question only; no scores or feedback now.')
      ..writeln('- No emojis, markdown, brackets, or placeholders.')
      ..writeln('- Never narrate actions or say "Okay, here we go".')
      ..writeln('- Probe vague answers, else advance; no repeats.')
      ..writeln('- $diffRule $focusRule');

    final cleanStage = _cleanField(stageDirective);
    if (cleanStage.isNotEmpty) {
      buffer.writeln(cleanStage);
    }

    if (includeSmallModelExample) {
      buffer.writeln(_smallModelInterviewExample);
    }

    return buffer.toString().trim();
  }

  /// Builds the concise, placeholder-free English Conversation system prompt.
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
    final cleanTopic = _cleanField(topic).isNotEmpty
        ? _cleanField(topic)
        : 'Daily Life';
    final cleanCandidate = resolveCandidateName(candidateName);
    final learnerNote = cleanCandidate.isNotEmpty ? ' Learner: $cleanCandidate.' : '';

    final buffer = StringBuffer()
      ..writeln(
        'You are a ${personality.label} English partner.$learnerNote Topic: $cleanTopic (${difficulty.label}).',
      )
      ..writeln('Rules:')
      ..writeln('- Plain spoken English: max 2 short sentences plus ONE simple question.')
      ..writeln('- ${mapDifficultyForEnglish(difficulty)} ${mapPersonalityInstruction(personality)}')
      ..writeln('- ${mapDialectInstruction(dialect)} ${mapConversationStyleInstruction(conversationStyle)}')
      ..writeln('- ${mapResponseStyleInstruction(responseStyle)} ${mapCorrectionInstruction(correctionMode)}')
      ..writeln('- No emojis, markdown, brackets, lists, placeholders, or parroting.');

    if (includeSmallModelExample) {
      buffer.writeln(_smallModelConversationExample);
    }

    return buffer.toString().trim();
  }

  // --- Dynamic Opening Turn Prompt (No Static Greetings) ---

  /// Builds the internal user-role trigger sent to the AI provider to generate
  /// the opening greeting and first question dynamically.
  /// Never shown in the transcript.
  static String buildInitialUserTrigger({
    required PracticeModule module,
    String? role,
    String? topic,
    String? targetCompany,
    String? candidateName,
  }) {
    final cleanName = resolveCandidateName(candidateName);
    if (module == PracticeModule.mockInterview) {
      final cleanRole = _cleanField(role);
      final cleanCompany = _cleanField(targetCompany);
      final contextParts = <String>[
        if (cleanRole.isNotEmpty) 'for the $cleanRole role',
        if (cleanCompany.isNotEmpty) 'at $cleanCompany',
        if (cleanName.isNotEmpty) 'with candidate $cleanName',
      ];
      final contextSuffix =
          contextParts.isEmpty ? '' : ' ${contextParts.join(' ')}';
      return 'Begin the interview$contextSuffix now. Give a brief natural greeting and ask your first opening question in 1-2 sentences.';
    }

    final cleanTopic = _cleanField(topic).isNotEmpty
        ? _cleanField(topic)
        : 'Daily Life';
    final namePart = cleanName.isNotEmpty ? ' with $cleanName' : '';
    return 'Start the English conversation$namePart about $cleanTopic now. Greet warmly in 1 short sentence and ask 1 natural opening question.';
  }

  // --- Rolling Window & Rule-Based History Summarizer ---

  /// Builds the minimal message list for an AI turn:
  /// optional 1-2 line local summary of older turns + last [recentLimit] turns + [currentUserInput].
  static List<Map<String, String>> buildConversationMessages({
    required List<TranscriptMessage> transcriptHistory,
    required String currentUserInput,
    int recentLimit = recentHistoryMessageLimit,
  }) {
    final cleanedHistory = transcriptHistory
        .where((m) => m.text.trim().isNotEmpty)
        .toList();

    // Avoid duplicating currentUserInput if caller already appended it
    final historyWithoutCurrent = (cleanedHistory.isNotEmpty &&
            !cleanedHistory.last.isAi &&
            cleanedHistory.last.text.trim() == currentUserInput.trim())
        ? cleanedHistory.sublist(0, cleanedHistory.length - 1)
        : cleanedHistory;

    final messages = <Map<String, String>>[];

    if (historyWithoutCurrent.length > recentLimit) {
      final splitAt = historyWithoutCurrent.length - recentLimit;
      final older = historyWithoutCurrent.sublist(0, splitAt);
      final summary = summarizeOlderTurnsLocally(older);
      if (summary.isNotEmpty) {
        messages.add({'role': 'system', 'content': summary});
      }
      for (final item in historyWithoutCurrent.sublist(splitAt)) {
        messages.add({
          'role': item.isAi ? 'assistant' : 'user',
          'content': _cleanField(item.text),
        });
      }
    } else {
      for (final item in historyWithoutCurrent) {
        messages.add({
          'role': item.isAi ? 'assistant' : 'user',
          'content': _cleanField(item.text),
        });
      }
    }

    messages.add({
      'role': 'user',
      'content': _cleanField(currentUserInput),
    });

    return messages;
  }

  /// Deterministically summarizes older conversation turns into 1-2 short lines
  /// without making any AI call.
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

  /// Simplifies [lastAiMessage] locally without calling the AI.
  static String buildSimplifiedRepeatReply(
    String lastAiMessage, {
    required String userInput,
  }) {
    final lowerUser = userInput.toLowerCase();
    final didNotUnderstand = lowerUser.contains('understand');

    // Extract the question sentence from the last AI reply
    final cleanLast = _cleanField(lastAiMessage);
    final qMatches = RegExp(r'[^.?!]*\?').allMatches(cleanLast).toList();
    var coreQuestion = qMatches.isNotEmpty
        ? qMatches.last.group(0)!.trim()
        : cleanLast;

    // Simplify overly formal phrasings for clarity
    coreQuestion = coreQuestion
        .replaceFirst(
          RegExp(r'^(?:could|would) you (?:please )?(?:tell me|explain|describe)\s+', caseSensitive: false),
          'Please explain ',
        )
        .replaceFirst(
          RegExp(r'^(?:can|could|would) you (?:please )?walk me through\s+', caseSensitive: false),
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

    // Capitalize first letter
    coreQuestion = coreQuestion[0].toUpperCase() + coreQuestion.substring(1);

    final prefix = didNotUnderstand
        ? 'Let me ask simply.'
        : 'Sure, here it is again.';
    return '$prefix $coreQuestion';
  }

  // --- End-of-Session Evaluation Prompt (Single Strict JSON Call) ---

  /// Builds system + user prompts for the single end-of-session JSON evaluation call,
  /// feeding code-computed speaking metrics and a compact transcript.
  static ({String systemPrompt, String userPrompt}) buildEvaluationPrompts({
    required PracticeModule module,
    required List<TranscriptMessage> transcriptHistory,
    required SpeakingMetricsSummary metrics,
    String? role,
    String? topic,
    DifficultyLevel difficulty = DifficultyLevel.intermediate,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
    String? targetCompany,
  }) {
    final isInterview = module == PracticeModule.mockInterview;
    final modeTitle = isInterview ? 'mock interview' : 'English conversation';

    final systemPrompt = '''
Evaluate this $modeTitle strictly from the transcript and metrics below.
Return ONLY valid JSON with no markdown or prose:
{
  "overall_score": <0-100>,
  "overall_grade": "<short grade>",
  "summary": "<1-2 concise sentences>",
  "communication": <0-100>,
  "fluency": <0-100>,
  "grammar": <0-100>,
  "confidence": <0-100>,
  "technical_relevance": <0-100>,
  "strengths": ["<s1>", "<s2>", "<s3>"],
  "improvements": ["<i1>", "<i2>", "<i3>"],
  "improved_sample_answer": "<1 concise upgraded version of the candidate's weakest answer>",
  "next_steps": ["<step 1>", "<step 2>"]
}''';

    final details = StringBuffer()
      ..writeln('Mode: ${module.title} | Level: ${difficulty.label}');
    if (isInterview) {
      final cleanRole = _cleanField(role);
      if (cleanRole.isNotEmpty) details.writeln('Role: $cleanRole');
      final cleanCo = _cleanField(targetCompany);
      if (cleanCo.isNotEmpty) details.writeln('Company: $cleanCo');
      if (technicalSkills.isNotEmpty) {
        details.writeln('Tech: ${technicalSkills.map(_cleanField).join(", ")}');
      }
      if (softSkills.isNotEmpty) {
        details.writeln('Soft: ${softSkills.map(_cleanField).join(", ")}');
      }
    } else {
      final cleanTopic = _cleanField(topic);
      if (cleanTopic.isNotEmpty) details.writeln('Topic: $cleanTopic');
    }

    details.writeln(
      'Code Metrics: wpm=${metrics.wordsPerMinute.round()}, '
      'fillers=${metrics.fillerCount}, '
      'answers=${metrics.answerCount}, '
      'avg_words=${metrics.avgAnswerWords.round()}, '
      'min_words=${metrics.minAnswerWords}, '
      'max_words=${metrics.maxAnswerWords}',
    );
    if (metrics.weakestAnswer.isNotEmpty) {
      details.writeln('Weakest Answer: "${_cleanField(metrics.weakestAnswer)}"');
    }

    // Compact transcript (cap each turn cleanly so small context windows never overflow)
    final compactLines = <String>[];
    int qIdx = 1;
    int aIdx = 1;
    for (final m in transcriptHistory) {
      final clean = _cleanField(m.text);
      if (clean.isEmpty) continue;
      final prefix = m.isAi ? 'Q${qIdx++}' : 'A${aIdx++}';
      compactLines.add('$prefix: ${_truncateWords(clean, 55)}');
    }

    final userPrompt = '''
$details
Transcript:
${compactLines.join('\n')}''';

    return (systemPrompt: systemPrompt.trim(), userPrompt: userPrompt.trim());
  }
}
