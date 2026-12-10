import '../../core/utils/text_sanitizer.dart';
import '../../data/enums/practice_enums.dart';
import '../../data/models/transcript_message.dart';
import '../../services/transcript_evaluator.dart'
    show SessionEvaluationResult, TranscriptEvaluator;
import '../ai_client.dart';
import '../configs/english_config.dart';
import '../conversation_agent.dart';
import '../memory/english_memory.dart';
import '../prompts/english_prompt_builder.dart';
import 'evaluation_report_parser.dart';

/// Dedicated English Conversation partner agent with separate prompt builder,
/// question-tracking memory, streaming responses, and end-of-session report.
class EnglishPartnerAgent implements ConversationAgent {
  final AiClient aiClient;
  final EnglishConfig config;
  final EnglishPromptBuilder promptBuilder;
  final EnglishMemory memory;
  final String _sessionCacheKey;

  AiCancellationHandle? _activeCancel;
  final AiCancellationHandle _backgroundCancel = AiCancellationHandle();

  EnglishPartnerAgent({
    required this.aiClient,
    required this.config,
    this.promptBuilder = const EnglishPromptBuilder(),
    String? sessionCacheKey,
  })  : memory = EnglishMemory(config),
        _sessionCacheKey =
            sessionCacheKey ?? 'english_${DateTime.now().millisecondsSinceEpoch}';

  @override
  PracticeModule get module => PracticeModule.englishConversation;

  @override
  void loadTranscript(List<TranscriptMessage> history) {
    memory.loadFromTranscript(history);
  }

  /// Pre-warms the model & static system prompt cache cleanly before first turn.
  Future<void> warmUp() async {
    final staticSystemPrompt = promptBuilder.buildSystemPrompt(
      config,
      memory,
      includeDynamicState: false,
    );
    await aiClient.warmUp(
      systemPrompt: staticSystemPrompt,
      cancelHandle: _backgroundCancel,
    );
  }

  @override
  Stream<String> open() async* {
    cancelActiveRequest();
    final handle = AiCancellationHandle();
    _activeCancel = handle;

    final systemPrompt = promptBuilder.buildSystemPrompt(
      config,
      memory,
      includeDynamicState: false,
    );
    final trigger = promptBuilder.buildOpeningTrigger(config);
    memory.recordOpeningTrigger(trigger);

    yield* aiClient.streamChat(
      AiChatRequest(
        systemPrompt: systemPrompt,
        messages: [
          {'role': 'user', 'content': trigger},
        ],
        temperature: 0.72,
        maxTokens: 160,
        disableReasoning: true,
        cacheRoutingKey: _sessionCacheKey,
      ),
      cancelHandle: handle,
    );
  }

  @override
  Stream<String> reply(
    String userInput, {
    String? messageId,
    String? timestamp,
  }) async* {
    cancelActiveRequest();
    final handle = AiCancellationHandle();
    _activeCancel = handle;

    memory.recordUserTurn(
      userInput,
      messageId: messageId,
      timestamp: timestamp,
      aiClient: aiClient,
      backgroundCancel: _backgroundCancel,
    );

    final systemPrompt = promptBuilder.buildSystemPrompt(
      config,
      memory,
      currentUserInput: userInput,
      includeDynamicState: false,
    );
    final directive = promptBuilder.buildTurnDirective(memory, userInput);
    final messages = memory.buildWireMessages(
      userInput,
      turnDirective: directive,
    );

    yield* aiClient.streamChat(
      AiChatRequest(
        systemPrompt: systemPrompt,
        messages: messages,
        temperature: 0.72,
        maxTokens: 170,
        disableReasoning: true,
        cacheRoutingKey: _sessionCacheKey,
      ),
      cancelHandle: handle,
    );
  }

  @override
  void commitAssistantReply(
    String visibleText, {
    bool interrupted = false,
    String? messageId,
    String? timestamp,
  }) {
    memory.commitAssistantReply(
      visibleText,
      interrupted: interrupted,
      messageId: messageId,
      timestamp: timestamp,
    );
  }

  @override
  void cancelActiveRequest() {
    _activeCancel?.cancel('Turn cancelled');
    _activeCancel = null;
  }

  @override
  Future<String> retryWithoutPlaceholders({
    required String rawReply,
    required String userInput,
  }) async {
    final handle = AiCancellationHandle();
    _activeCancel = handle;

    final systemPrompt = promptBuilder.buildSystemPrompt(
      config,
      memory,
      currentUserInput: userInput,
    );
    final messages = memory.buildRecentMessages(userInput);

    final raw = await aiClient.completeChat(
      AiChatRequest(
        systemPrompt: systemPrompt,
        messages: [
          ...messages,
          {'role': 'assistant', 'content': rawReply},
          {
            'role': 'user',
            'content':
                'Reply again naturally in plain spoken English without brackets, placeholders, or emojis, in 1 to 3 short sentences.',
          },
        ],
        temperature: 0.65,
        maxTokens: 160,
        disableReasoning: true,
        cacheRoutingKey: _sessionCacheKey,
      ),
      cancelHandle: handle,
    );

    return TextSanitizer.sanitize(raw, enforceSentenceLimit: true);
  }

  @override
  Future<SessionEvaluationResult> generateFeedbackReport({
    Duration? sessionDuration,
    List<TranscriptMessage>? transcriptOverride,
  }) async {
    final history = transcriptOverride ?? memory.allTurns;
    final userMessages =
        history.where((m) => !m.isAi && m.text.trim().isNotEmpty).toList();
    final totalUserWords = userMessages.fold<int>(
      0,
      (sum, m) => sum + m.text.trim().split(RegExp(r'\s+')).length,
    );

    if (userMessages.isEmpty || totalUserWords < 3) {
      return SessionEvaluationResult(
        overallScore: 0,
        overallGrade: 'Insufficient Data',
        summary:
            'Insufficient conversation data to evaluate. No substantive student turns were recorded during this session.',
        metrics: const [
          'English Fluency',
          'Grammar',
          'Vocabulary',
          'Pronunciation',
          'Confidence',
          'Sentence Formation',
          'Speaking Clarity',
          'Comprehension',
          'Conversation Skills',
          'Filler Word Control',
        ]
            .map(
              (title) => TranscriptEvaluator.emptyMetric(title, 'Insufficient Data'),
            )
            .toList(),
        keyStrengths: const ['No evaluated student turns recorded.'],
        areasToImprove: const [
          'Speak or write a few responses to receive personalized English feedback.',
        ],
        improvementTips: const [
          'Share 2 to 3 sentences per turn to get meaningful fluency and grammar insights.',
        ],
      );
    }

    final speakingMetrics = TranscriptEvaluator.computeSpeakingMetrics(
      history,
      sessionDuration: sessionDuration,
    );
    final prompts = promptBuilder.buildFeedbackReportPrompts(
      config: config,
      transcriptHistory: history,
      metrics: speakingMetrics,
    );

    final handle = AiCancellationHandle();
    _activeCancel = handle;

    for (var attempt = 0; attempt < 2; attempt++) {
      final rawReply = await aiClient.completeChat(
        AiChatRequest(
          systemPrompt: prompts.systemPrompt,
          messages: [
            {
              'role': 'user',
              'content': attempt == 0
                  ? prompts.userPrompt
                  : '${prompts.userPrompt}\n\nIMPORTANT: Output ONE complete compact JSON object with all required keys, keeping each note under 14 words.',
            },
          ],
          temperature: attempt == 0 ? 0.2 : 0.1,
          maxTokens: 1400,
          stop: const [],
          disableReasoning: true,
          isReportCall: true,
          receiveTimeout: const Duration(seconds: 90),
        ),
        cancelHandle: handle,
      );

      final parsed = EvaluationReportParser.parse(
        rawReply,
        PracticeModule.englishConversation,
        speakingMetrics: speakingMetrics,
        transcriptHistory: history,
      );
      if (parsed != null) return parsed;
    }

    throw const AiClientException(
      'Failed to parse valid English conversation feedback report from AI response.',
    );
  }

  @override
  Future<void> close() async {
    cancelActiveRequest();
    _backgroundCancel.cancel('Session closed');
    memory.reset();
    _backgroundCancel.reset();
  }
}
