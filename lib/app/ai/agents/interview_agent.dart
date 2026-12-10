import '../../core/utils/text_sanitizer.dart';
import '../../data/enums/practice_enums.dart';
import '../../data/models/transcript_message.dart';
import '../../services/transcript_evaluator.dart'
    show SessionEvaluationResult, TranscriptEvaluator;
import '../ai_client.dart';
import '../configs/interview_config.dart';
import '../conversation_agent.dart';
import '../memory/interview_memory.dart';
import '../prompts/interview_prompt_builder.dart';
import 'evaluation_report_parser.dart';

/// Dedicated Mock Interview conversational agent with separate prompt builder,
/// stage/topic/evidence memory, live streaming, and structured end report.
class InterviewAgent implements ConversationAgent {
  final AiClient aiClient;
  final InterviewConfig config;
  final InterviewPromptBuilder promptBuilder;
  final InterviewMemory memory;
  final String _sessionCacheKey;

  AiCancellationHandle? _activeCancel;
  final AiCancellationHandle _backgroundCancel = AiCancellationHandle();

  InterviewAgent({
    required this.aiClient,
    required this.config,
    this.promptBuilder = const InterviewPromptBuilder(),
    String? sessionCacheKey,
  })  : memory = InterviewMemory(config),
        _sessionCacheKey =
            sessionCacheKey ?? 'interview_${DateTime.now().millisecondsSinceEpoch}';

  @override
  PracticeModule get module => PracticeModule.mockInterview;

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
        temperature: 0.65,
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
      includeDynamicState: false,
    );
    final cue = promptBuilder.buildLiveTurnCue(memory);
    final messages = memory.buildWireMessages(
      userInput,
      turnDirective: cue,
    );

    yield* aiClient.streamChat(
      AiChatRequest(
        systemPrompt: systemPrompt,
        messages: messages,
        temperature: 0.65,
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

    final systemPrompt = promptBuilder.buildSystemPrompt(config, memory);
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
                'Reply again in plain spoken English with zero brackets, placeholders, or emojis, in 1 to 3 short sentences.',
          },
        ],
        temperature: 0.55,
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
            'Insufficient conversation data to evaluate. No substantive candidate answers were recorded during this session.',
        metrics: const [
          'Confidence',
          'Communication Skills',
          'Answer Quality',
          'Technical Knowledge',
          'Problem-Solving Skills',
          'Answer Structure',
          'English Fluency',
          'Professionalism',
          'Interview Readiness',
          'Response Relevance',
        ]
            .map(
              (title) => TranscriptEvaluator.emptyMetric(title, 'Insufficient Data'),
            )
            .toList(),
        keyStrengths: const ['No evaluated answers recorded.'],
        areasToImprove: const [
          'Provide spoken or written answers during the mock interview to receive detailed feedback.',
        ],
        improvementTips: const [
          'Answer each question with 2 to 3 concrete sentences.',
        ],
      );
    }

    final speakingMetrics = TranscriptEvaluator.computeSpeakingMetrics(
      history,
      sessionDuration: sessionDuration,
    );
    final prompts = promptBuilder.buildFeedbackReportPrompts(
      config: config,
      memory: memory,
      transcriptHistory: history,
      metrics: speakingMetrics,
    );

    final handle = AiCancellationHandle();
    _activeCancel = handle;

    final expectedSkills = <String>[
      ...config.technicalSkills,
      ...config.softSkills,
    ];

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
          maxTokens: 1600,
          stop: const [],
          disableReasoning: true,
          isReportCall: true,
          receiveTimeout: const Duration(seconds: 90),
        ),
        cancelHandle: handle,
      );

      final parsed = EvaluationReportParser.parse(
        rawReply,
        PracticeModule.mockInterview,
        speakingMetrics: speakingMetrics,
        expectedSelectedSkills: expectedSkills,
        untestedTopics: memory.remainingTopics,
        transcriptHistory: history,
      );
      if (parsed != null) return parsed;
    }

    throw const AiClientException(
      'Failed to parse valid mock interview feedback report from AI response.',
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
