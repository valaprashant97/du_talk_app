import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';
import '../services/transcript_evaluator.dart' show SessionEvaluationResult;

/// Common lifecycle interface implemented independently by Mock Interview and
/// English Conversation agents.
abstract class ConversationAgent {
  PracticeModule get module;

  /// Opens the conversation and streams the dynamic opening turn from the AI.
  Stream<String> open();

  /// Streams the next contextual AI response for [userInput].
  Stream<String> reply(
    String userInput, {
    String? messageId,
    String? timestamp,
  });

  /// Commits only the visible/spoken portion of an AI reply into memory.
  /// When [interrupted] is true, partial unshown/unspoken text is discarded.
  void commitAssistantReply(
    String visibleText, {
    bool interrupted = false,
    String? messageId,
    String? timestamp,
  });

  /// Hydrates session memory when resuming an existing persisted transcript.
  void loadTranscript(List<TranscriptMessage> history);

  /// Cancels any active streaming/completion HTTP request immediately.
  void cancelActiveRequest();

  /// Single silent retry when raw streamed text contained unresolved placeholders.
  Future<String> retryWithoutPlaceholders({
    required String rawReply,
    required String userInput,
  });

  /// Executes the dedicated end-of-session feedback report call.
  Future<SessionEvaluationResult> generateFeedbackReport({
    Duration? sessionDuration,
  });

  /// Closes the agent, cancels in-flight work, and resets session memory.
  Future<void> close();
}
