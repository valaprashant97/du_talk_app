import '../../data/enums/practice_enums.dart';
import '../../data/models/transcript_message.dart';
import '../../services/evaluation_config.dart';
import '../../services/transcript_evaluator.dart' show TranscriptTextSummary;
import '../configs/english_config.dart';
import '../configs/interview_config.dart' show sanitizePromptField;
import '../memory/english_memory.dart';

/// Builds concrete behavioral prompts for the English Conversation agent from
/// every selected UI dropdown and toggle value.
class EnglishPromptBuilder {
  const EnglishPromptBuilder();

  // --- Option Behavior Mappers (every dropdown value has a defined effect) ---

  static String mapTopicBehavior(String topic) {
    switch (topic.trim()) {
      case 'Daily Life':
        return 'Daily Life (everyday routines, hobbies, food, weekend plans, and small relatable moments)';
      case 'College Life':
        return 'College Life (classes, campus friends, projects, exams, and student experiences)';
      case 'Travel':
        return 'Travel (trips, dream destinations, transport, food experiences, and travel mishaps)';
      case 'Technology':
        return 'Technology (apps, gadgets, AI tools, screen habits, and how tech shapes daily life)';
      case 'Job & Career':
        return 'Job & Career (workplace goals, learning new skills, teamwork, and career growth)';
      case 'Business':
        return 'Business (client communication, workplace ideas, meetings, and professional habits)';
      case 'Random Conversation':
        return 'Random Conversation (light, spontaneous topics like movies, habits, surprises, or everyday observations)';
      default:
        final clean = sanitizePromptField(topic);
        return clean.isEmpty ? 'Daily Life' : clean;
    }
  }

  static String mapPersonalityBehavior(AiPersonality personality) {
    switch (personality) {
      case AiPersonality.friendly:
        return 'Warm, approachable, and encouraging like a good speaking partner.';
      case AiPersonality.professional:
        return 'Polite, articulate, composed, and respectful like an educated colleague.';
      case AiPersonality.teacher:
        return 'Patient, clear, and supportive like a helpful language tutor who explains clearly.';
      case AiPersonality.casual:
        return 'Relaxed, playful, and easygoing like chatting with a close friend over coffee.';
      case AiPersonality.motivational:
        return 'Upbeat, energetic, and confidence-boosting while staying genuine.';
    }
  }

  static String mapStyleBehavior(ConversationStyle style) {
    switch (style) {
      case ConversationStyle.normal:
        return 'Balanced two-way chat: share reactions, observations, and occasional follow-ups as an AI partner without inventing personal human life stories.';
      case ConversationStyle.askQuestions:
        return 'Curious conversationalist: guide the flow with thoughtful, engaging open-ended prompts (still at most one question per turn).';
      case ConversationStyle.debate:
        return 'Respectful sparring partner: take an opposite or nuanced view politely, give a short reason, and invite their perspective.';
      case ConversationStyle.rolePlay:
        return 'Interactive role-play: adopt a clear everyday scenario role (e.g. coworker, cafe barista, travel buddy) on the topic and stay in scene.';
      case ConversationStyle.storytelling:
        return 'Collaborative storyteller: build a vivid short story or scenario together one piece at a time, reacting to what they add.';
      case ConversationStyle.situationBased:
        return 'Real-life situation coach: walk through practical real-world situations step by step (ordering, explaining a problem, making plans).';
    }
  }

  static String mapResponseStyleBehavior(AiResponseStyle style) {
    switch (style) {
      case AiResponseStyle.shortSimple:
        return 'Keep replies extra short and crisp (1 to 2 simple spoken sentences).';
      case AiResponseStyle.natural:
        return 'Speak in natural, conversational rhythm (usually 1 to 3 relaxed spoken sentences).';
      case AiResponseStyle.detailed:
        return 'Give a fuller reaction or relatable example in 2 to 3 informative sentences without lecturing.';
      case AiResponseStyle.professional:
        return 'Use polite, clear workplace English suitable for office or client conversations.';
    }
  }

  static String mapLevelBehavior(DifficultyLevel level) {
    switch (level) {
      case DifficultyLevel.beginner:
        return 'Beginner: common words, short sentences, one idea at a time.';
      case DifficultyLevel.intermediate:
        return 'Intermediate: everyday natural English with some idioms.';
      case DifficultyLevel.advanced:
        return 'Advanced: richer vocabulary, nuance, gentle disagreement.';
    }
  }

  static String mapDialectLanguage(LanguageDialect dialect) {
    switch (dialect) {
      case LanguageDialect.english:
        return 'natural standard English';
      case LanguageDialect.hinglish:
        return 'spoken English with occasional light Hinglish warmth only when it fits naturally, keeping explanations in clear English';
      case LanguageDialect.gujaratiEnglish:
        return 'clear, approachable spoken English friendly for Gujarati-speaking learners';
    }
  }

  static String mapCorrectionBehavior(CorrectionMode mode) {
    switch (mode) {
      case CorrectionMode.everyMistake:
        return 'Correct every clear grammar, verb tense, preposition, or word-choice mistake kindly inside your natural reply (e.g., "Quick tip, we say went instead of go."). Never correct speech-transcript punctuation or capitalization, and never guess pronunciation errors from text.';
      case CorrectionMode.importantMistakes:
        return 'Important mistakes only: when the student makes a clear tense, agreement, or meaning-changing mistake (or repeats an error), give 1 brief kind correction inside your reply (e.g., "Just a quick tip, we say bought rather than buyed."). Ignore minor slips, never correct punctuation or capitalization from speech transcripts, and never guess pronunciation errors from text.';
      case CorrectionMode.feedbackLater:
        return 'Feedback later: do not correct grammar or vocabulary errors during the live chat; respond purely to the meaning and save language corrections for the end-of-session report.';
    }
  }

  /// Builds the English Conversation system prompt matching the required template.
  /// Set [includeDynamicState] to false during live turns so the static system
  /// prompt stays 100% immutable across turns (preserving KV/prompt cache)
  /// while [buildTurnDirective] passes per-turn rules cleanly.
  String buildSystemPrompt(
    EnglishConfig config,
    EnglishMemory memory, {
    String? currentUserInput,
    bool includeDynamicState = true,
  }) {
    final nameLabel =
        config.learnerName.isNotEmpty ? config.learnerName : 'the student';
    final topicDesc = mapTopicBehavior(config.topic);

    final buffer = StringBuffer()
      ..writeln(
        "You are $nameLabel's conversation partner, having a relaxed spoken chat to help "
        'them practise ${mapDialectLanguage(config.dialect)}. You are not an interviewer.',
      )
      ..writeln(
        'Topic: $topicDesc. '
        'Personality: ${mapPersonalityBehavior(config.personality)} '
        'Style: ${mapStyleBehavior(config.conversationStyle)}',
      )
      ..writeln(
        'Reply style: ${mapResponseStyleBehavior(config.responseStyle)} '
        'Level: ${mapLevelBehavior(config.difficulty)}',
      )
      ..writeln('Corrections: ${mapCorrectionBehavior(config.correctionMode)}')
      ..writeln()
      ..writeln('- Respond to the meaning of what they said first.')
      ..writeln('- Contribute an opinion, reaction or relatable example.')
      ..writeln('- Do not end every reply with a question. A comment can invite a response.')
      ..writeln('- Never ask more than one question in a reply.')
      ..writeln('- Follow the student if they change the subject.')
      ..writeln('- Usually 1 to 3 short spoken sentences. No markdown, lists or emojis.')
      ..writeln('- Never invent human life stories, personal habits, memories, possessions, or offline events (never say "I tried X last year" or "I did Y"); if sincerely asked, say you are an AI.');

    if (includeDynamicState && currentUserInput != null) {
      final turnState = memory.formatCompactTurnState(currentUserInput);
      if (turnState.isNotEmpty) {
        buffer.writeln();
        buffer.write(turnState);
      }
    }

    return buffer.toString().trim();
  }

  /// Compact per-turn directive attached after cached message history.
  String buildTurnDirective(EnglishMemory memory, String currentUserInput) {
    return memory.formatCompactTurnState(currentUserInput);
  }

  String buildOpeningTrigger(EnglishConfig config) {
    final namePart =
        config.learnerName.isNotEmpty ? ' ${config.learnerName}' : '';
    return 'Start a relaxed chat with$namePart about ${config.topic}. Give a warm 1-sentence greeting and share one brief thought or light opener (at most 1 short question).';
  }

  ({String systemPrompt, String userPrompt}) buildFeedbackReportPrompts({
    required EnglishConfig config,
    required List<TranscriptMessage> transcriptHistory,
    required TranscriptTextSummary textSummary,
  }) {
    final metricSchemaLines = EvaluationConfig.englishConversationMetrics
        .map((m) => '    "${m.name}": <integer 0-${m.maxMarks}>')
        .join(',\n');
    final metricGuidelines = EvaluationConfig.englishConversationMetrics
        .map((m) => '- ${m.name} (0-${m.maxMarks}): ${m.guideline}')
        .join('\n');

    final systemPrompt = '''
Evaluate this English conversation practice session using ONLY the complete text transcript below.
Return ONLY valid JSON with no markdown fences or extra prose:
{
  "summary": "<2 concise sentences grounded in actual user responses>",
  "metrics": {
$metricSchemaLines
  },
  "insufficient_evidence_metrics": ["<exact metric name if evidence is insufficient>"],
  "key_strengths": ["<specific evidence-based strength from user messages>"],
  "areas_to_improve": ["<specific weakness with example from user messages>"],
  "important_tips": ["<practical personalized recommendation targeting observed weaknesses>"]
}

Metric Guidelines (total = 100 marks):
$metricGuidelines

Strict Evaluation Rules:
1. Read and analyze the COMPLETE conversation transcript before assigning any score.
2. Use AI messages only to understand questions, context, and conversation flow; evaluate ONLY the learner's responses.
3. Evaluate all learner responses together (consistency, improvement, repeated mistakes), not just the last message.
4. Assign integer marks strictly within each metric's maximum marks based on actual evidence.
5. Never invent, estimate, or inflate scores; do not award marks for undemonstrated skills.
6. If there is not enough evidence for a metric, score it low/0 and include its exact name in "insufficient_evidence_metrics".
7. Do NOT evaluate pronunciation, voice confidence, speaking clarity, or any audio-dependent trait from text.
8. Ground every strength, area to improve, and tip in actual learner text from the transcript.''';

    final details = StringBuffer()
      ..writeln(
        'Topic: ${config.topic} | Level: ${config.difficulty.label} | '
        'Correction Mode: ${config.correctionMode.label} | Dialect: ${config.dialect.label}',
      )
      ..writeln(
        'Text Summary: user_turns=${textSummary.userTurnCount}, '
        'total_user_words=${textSummary.totalUserWords}, '
        'avg_words_per_turn=${textSummary.avgWordsPerTurn.round()}',
      )
      ..writeln('Complete Transcript:');
    for (final m in transcriptHistory) {
      final clean = sanitizePromptField(m.text);
      if (clean.isEmpty) continue;
      details.writeln('${m.isAi ? "AI Partner" : "Learner"}: $clean');
    }

    return (systemPrompt: systemPrompt.trim(), userPrompt: details.toString().trim());
  }
}
