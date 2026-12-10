import '../../data/enums/practice_enums.dart';
import '../../modules/session/controllers/session_controller.dart';
import 'interview_config.dart' show resolveStudentName, sanitizePromptField;

/// Typed configuration for the English Conversation agent, built exclusively
/// from the session setup screen plus the student's name only.
class EnglishConfig {
  final String learnerName;
  final String topic;
  final AiPersonality personality;
  final LanguageDialect dialect;
  final CorrectionMode correctionMode;
  final ConversationStyle conversationStyle;
  final AiResponseStyle responseStyle;
  final DifficultyLevel difficulty;

  EnglishConfig({
    String? learnerName,
    String? topic,
    this.personality = AiPersonality.friendly,
    this.dialect = LanguageDialect.english,
    this.correctionMode = CorrectionMode.importantMistakes,
    this.conversationStyle = ConversationStyle.normal,
    this.responseStyle = AiResponseStyle.natural,
    this.difficulty = DifficultyLevel.intermediate,
  })  : learnerName = resolveStudentName(learnerName),
        topic = _resolveTopic(topic);

  static String _resolveTopic(String? raw) {
    final clean = sanitizePromptField(raw);
    return clean.isEmpty ? 'Daily Life' : clean;
  }

  /// Constructs an [EnglishConfig] from [SessionController] setup fields and
  /// ONLY [learnerName] from profile.
  factory EnglishConfig.fromSession(
    SessionController? session, {
    String? learnerName,
  }) {
    final rawTopic = (session?.isCustomTopic == true &&
            session?.customTopicController.text.trim().isNotEmpty == true)
        ? session!.customTopicController.text
        : session?.selectedTopic.value;

    return EnglishConfig(
      learnerName: learnerName,
      topic: rawTopic,
      personality: session?.selectedPersonality.value ?? AiPersonality.friendly,
      dialect: session?.selectedDialect.value ?? LanguageDialect.english,
      correctionMode:
          session?.selectedCorrectionMode.value ?? CorrectionMode.importantMistakes,
      conversationStyle:
          session?.selectedConversationStyle.value ?? ConversationStyle.normal,
      responseStyle:
          session?.selectedResponseStyle.value ?? AiResponseStyle.natural,
      difficulty: session?.englishDifficulty.value ?? DifficultyLevel.intermediate,
    );
  }
}
