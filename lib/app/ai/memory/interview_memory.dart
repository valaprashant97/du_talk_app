import 'dart:async';
import 'dart:math' as math;
import '../../data/enums/practice_enums.dart';
import '../../data/models/transcript_message.dart';
import '../ai_client.dart';
import '../configs/interview_config.dart';

/// Structured Mock Interview stages progressing naturally with candidate answers.
enum InterviewStage {
  greeting('Greeting'),
  background('Background'),
  coreQuestions('Core Questions'),
  scenario('Scenario'),
  candidateQuestions("Candidate's Questions"),
  close('Close');

  final String label;
  const InterviewStage(this.label);
}

enum CandidateAnswerSignal {
  opening,
  strong,
  vague,
  dontKnow,
  candidateQuestion,
  normal,
}

/// Self-contained state and rolling memory for the Mock Interview agent.
class InterviewMemory {
  /// Tuned 6-10 exchange window: hold up to 20 messages (10 exchanges) before
  /// chunk-trimming back down to 12 recent messages (6 exchanges) so prompt/KV
  /// prefixes stay warm across normal 10-turn sessions instead of sliding every turn.
  static const int recentMessageLimit = 22;
  static const int trimKeepMessages = 14;

  final InterviewConfig config;
  final List<TranscriptMessage> _turns = [];
  final List<Map<String, String>> _wireTurns = [];
  final List<String> _coveredTopics = [];
  final List<String> _remainingTopics = [];
  final List<String> _askedQuestions = [];
  final List<String> _strengths = [];
  final List<String> _gaps = [];
  final List<String> _candidateFacts = [];

  InterviewStage _stage = InterviewStage.greeting;
  String _currentTopic = 'Introduction';
  int _probesOnCurrentTopic = 0;
  String _latestTurnNote = 'Open with a short warm greeting and 1 opening question.';
  String _backgroundSummary = '';
  int _summarizedCount = 0;
  int _llmSummarizedCount = 0;
  int _wireTrimAnchor = 0;
  bool _isSummarizing = false;

  InterviewMemory(this.config) {
    _initializeTopics();
  }

  void _initializeTopics() {
    _remainingTopics.clear();
    if (config.interviewType == InterviewType.hr ||
        config.interviewType == InterviewType.nonTechnical) {
      _remainingTopics.addAll(config.softSkills);
      _remainingTopics.addAll(config.technicalSkills);
    } else {
      _remainingTopics.addAll(config.technicalSkills);
      _remainingTopics.addAll(config.softSkills);
    }

    if (_remainingTopics.isEmpty) {
      _remainingTopics.addAll(switch (config.interviewType) {
        InterviewType.hr => const ['Motivation', 'Teamwork', 'Conflict Resolution'],
        InterviewType.nonTechnical => const ['Problem Solving', 'Stakeholder Communication', 'Adaptability'],
        InterviewType.internshipPlacement => const ['Academic Projects', 'Core Fundamentals', 'Teamwork'],
        InterviewType.technical => const ['Architecture', 'Debugging', 'System Trade-offs'],
      });
    }
  }

  InterviewStage get stage => _stage;
  String get currentTopic => _currentTopic;
  List<String> get coveredTopics => List.unmodifiable(_coveredTopics);
  List<String> get remainingTopics => List.unmodifiable(_remainingTopics);
  List<String> get askedQuestions => List.unmodifiable(_askedQuestions);
  List<String> get strengths => List.unmodifiable(_strengths);
  List<String> get gaps => List.unmodifiable(_gaps);
  String get latestTurnNote => _latestTurnNote;
  String get backgroundSummary => _backgroundSummary;
  List<TranscriptMessage> get allTurns => List.unmodifiable(_turns);

  /// Hydrates memory when resuming an existing persisted session transcript.
  void loadFromTranscript(List<TranscriptMessage> existing) {
    reset();
    for (final msg in existing) {
      if (msg.text.trim().isEmpty) continue;
      _turns.add(msg);
      final cleanWire = sanitizePromptField(msg.text);
      if (cleanWire.isNotEmpty) {
        _wireTurns.add({
          'role': msg.isAi ? 'assistant' : 'user',
          'content': cleanWire,
        });
      }
      if (msg.isAi) {
        _extractAskedQuestions(msg.text);
      } else {
        _recordCandidateFact(msg.text);
      }
    }
    final aiCount = _turns.where((m) => m.isAi).length;
    if (aiCount == 0) {
      _stage = InterviewStage.greeting;
    } else if (aiCount == 1) {
      _stage = InterviewStage.background;
    } else if (aiCount >= config.totalTargetTurns - 1) {
      _stage = InterviewStage.close;
    } else if (aiCount == config.totalTargetTurns - 2) {
      _stage = InterviewStage.candidateQuestions;
    } else {
      _stage = InterviewStage.coreQuestions;
      final advanceCount = math.min(_remainingTopics.length, math.max(0, aiCount - 2));
      for (int i = 0; i < advanceCount; i++) {
        _markTopicCovered(_remainingTopics.first);
      }
    }
  }

  void reset() {
    _turns.clear();
    _wireTurns.clear();
    _coveredTopics.clear();
    _askedQuestions.clear();
    _strengths.clear();
    _gaps.clear();
    _candidateFacts.clear();
    _initializeTopics();
    _stage = InterviewStage.greeting;
    _currentTopic = 'Introduction';
    _probesOnCurrentTopic = 0;
    _latestTurnNote = 'Open with a short warm greeting and 1 opening question.';
    _backgroundSummary = '';
    _summarizedCount = 0;
    _llmSummarizedCount = 0;
    _wireTrimAnchor = 0;
    _isSummarizing = false;
  }

  /// Records the initial opening trigger into wire history so Turn 1 extends
  /// Turn 0's KV prefix without invalidating message index 1.
  void recordOpeningTrigger(String wireTrigger) {
    final clean = wireTrigger.trim();
    if (clean.isEmpty) return;
    if (_wireTurns.isEmpty) {
      _wireTurns.add({'role': 'user', 'content': clean});
    }
  }

  /// Appends the student's message (deduplicating if already present) and
  /// advances the interview state based on answer quality and stage.
  void recordUserTurn(
    String userText, {
    String? messageId,
    String? timestamp,
    AiClient? aiClient,
    AiCancellationHandle? backgroundCancel,
  }) {
    final clean = userText.trim();
    if (clean.isEmpty) return;

    if (_turns.isEmpty ||
        _turns.last.isAi ||
        _turns.last.text.trim() != clean) {
      _turns.add(
        TranscriptMessage(
          id: messageId ?? 'user_${DateTime.now().millisecondsSinceEpoch}',
          isAi: false,
          senderName: 'You',
          text: clean,
          timestamp: timestamp ?? '',
        ),
      );
    }

    _recordCandidateFact(clean);
    final signal = classifyAnswer(clean);
    _advanceStateForUserAnswer(clean, signal);
    _scheduleBackgroundSummaryIfNeeded(aiClient, backgroundCancel);
  }

  /// Stores ONLY what the student actually saw/heard on screen or audio.
  void commitAssistantReply(
    String visibleText, {
    bool interrupted = false,
    String? messageId,
    String? timestamp,
  }) {
    final clean = visibleText.trim();
    if (clean.isEmpty) return;

    _turns.add(
      TranscriptMessage(
        id: messageId ?? 'ai_${DateTime.now().millisecondsSinceEpoch}',
        isAi: true,
        senderName: 'DuTalk AI',
        text: clean,
        timestamp: timestamp ?? '',
      ),
    );
    _wireTurns.add({'role': 'assistant', 'content': clean});
    _extractAskedQuestions(clean);
    if (interrupted) {
      _latestTurnNote =
          'Previous AI reply was interrupted; continue naturally from what the candidate says.';
    }
  }

  CandidateAnswerSignal classifyAnswer(String answer) {
    final lower = answer.toLowerCase().trim();
    final words = lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

    final isDontKnow = RegExp(
      r"\b(i don't know|i do not know|no idea|not sure|can't remember|haven't used|never used|don't remember|skip)\b",
    ).hasMatch(lower);
    if (isDontKnow && words.length <= 24) {
      return CandidateAnswerSignal.dontKnow;
    }

    if (lower.endsWith('?') ||
        RegExp(r'^(?:can|could|what|how|why|do|does|is|are|tell me)\b.*\?$')
            .hasMatch(lower)) {
      return CandidateAnswerSignal.candidateQuestion;
    }

    final hasConcreteMarkers = RegExp(
      r'\b(because|for example|for instance|specifically|trade-off|tradeoff|latency|cache|async|stream|state|database|sql|index|test|debug|conflict|team|deadline|result|improved|reduced|built|implemented|designed)\b',
    ).hasMatch(lower);

    if (words.length < 10 && !hasConcreteMarkers) {
      return CandidateAnswerSignal.vague;
    }
    if (words.length >= 18 || hasConcreteMarkers) {
      return CandidateAnswerSignal.strong;
    }
    return CandidateAnswerSignal.normal;
  }

  void _advanceStateForUserAnswer(String answer, CandidateAnswerSignal signal) {
    final snippet = _truncateWords(answer, 14);
    final aiTurnCount = _turns.where((m) => m.isAi).length;

    if (signal == CandidateAnswerSignal.candidateQuestion &&
        _stage != InterviewStage.candidateQuestions) {
      _latestTurnNote =
          'As the interviewer, answer their question briefly in general terms (no private company info), then ask 1 question on $_currentTopic.';
      return;
    }

    switch (_stage) {
      case InterviewStage.greeting:
        _stage = InterviewStage.background;
        _currentTopic = 'Candidate Background';
        _probesOnCurrentTopic = 0;
        _latestTurnNote =
            'Acknowledge briefly and ask 1 question about their background or recent project for ${config.jobRole}.';
        break;

      case InterviewStage.background:
        if (signal == CandidateAnswerSignal.vague && _probesOnCurrentTopic == 0) {
          _probesOnCurrentTopic = 1;
          _gaps.add('Background answer was brief ("$snippet")');
          _latestTurnNote =
              'Their answer was brief; ask them for 1 concrete project example.';
          return;
        }
        if (signal == CandidateAnswerSignal.strong) {
          _strengths.add('Clear background summary ("$snippet")');
        }
        _stage = InterviewStage.coreQuestions;
        _pickNextCoreTopic();
        _latestTurnNote =
            'React briefly to what they shared and ask 1 clear question on $_currentTopic.';
        break;

      case InterviewStage.coreQuestions:
        if (signal == CandidateAnswerSignal.dontKnow) {
          final previousTopic = _currentTopic;
          _gaps.add('Unsure on $previousTopic ("$snippet")');
          _markTopicCovered(previousTopic);
          _pickNextCoreTopicOrScenario(aiTurnCount);
          _latestTurnNote =
              'Candidate did not know $previousTopic. Reassure briefly, give at most 1 short 1-sentence hint, then switch to a NEW topic ($_currentTopic) and do not ask about $previousTopic again.';
          return;
        }

        if (signal == CandidateAnswerSignal.vague && _probesOnCurrentTopic < 1) {
          _probesOnCurrentTopic++;
          _gaps.add('Brief/vague answer on $_currentTopic ("$snippet")');
          _latestTurnNote =
              'Probe deeper into $_currentTopic with 1 follow-up asking for a specific example.';
          return;
        }

        if (signal == CandidateAnswerSignal.strong) {
          _strengths.add('Solid detail on $_currentTopic ("$snippet")');
          if (_probesOnCurrentTopic < 1) {
            _probesOnCurrentTopic++;
            _latestTurnNote =
                'Follow up once on $_currentTopic asking about a trade-off or edge case.';
            return;
          }
        }

        _markTopicCovered(_currentTopic);
        _pickNextCoreTopicOrScenario(aiTurnCount);
        break;

      case InterviewStage.scenario:
        if (signal == CandidateAnswerSignal.strong) {
          _strengths.add('Strong scenario reasoning ("$snippet")');
        } else if (signal == CandidateAnswerSignal.dontKnow ||
            signal == CandidateAnswerSignal.vague) {
          _gaps.add('Needs deeper scenario reasoning ("$snippet")');
        }
        if (_probesOnCurrentTopic == 0 &&
            aiTurnCount < config.totalTargetTurns - 2) {
          _probesOnCurrentTopic++;
          _latestTurnNote =
              'Follow up once on their scenario answer (trade-off or edge case) before wrapping up.';
          return;
        }
        _markTopicCovered('Scenario');
        _stage = InterviewStage.candidateQuestions;
        _currentTopic = "Candidate's Questions";
        _probesOnCurrentTopic = 0;
        _latestTurnNote =
            'Ask the candidate clearly: "Do you have any questions for me about the ${config.jobRole} role or team?"';
        break;

      case InterviewStage.candidateQuestions:
        _stage = InterviewStage.close;
        _currentTopic = 'Close';
        _latestTurnNote =
            'As the interviewer, answer their question briefly in general terms and close warmly.';
        break;

      case InterviewStage.close:
        _latestTurnNote =
            'Thank them warmly and close the interview in 1 to 2 sentences without a new question.';
        break;
    }
  }

  void _pickNextCoreTopic() {
    _probesOnCurrentTopic = 0;
    if (_remainingTopics.isNotEmpty) {
      _currentTopic = _remainingTopics.first;
    } else {
      _currentTopic = 'Role Fundamentals';
    }
  }

  void _pickNextCoreTopicOrScenario(int aiTurnCount) {
    _probesOnCurrentTopic = 0;
    if (aiTurnCount >= config.totalTargetTurns - 2) {
      _stage = InterviewStage.candidateQuestions;
      _currentTopic = "Candidate's Questions";
      _latestTurnNote =
          'Ask the candidate clearly: "Do you have any questions for me about the ${config.jobRole} role or team?"';
      return;
    }
    if (_remainingTopics.isEmpty ||
        (_coveredTopics.length >= 3 && aiTurnCount >= config.totalTargetTurns - 3)) {
      _stage = InterviewStage.scenario;
      _currentTopic = 'Real-World Scenario';
      _latestTurnNote =
          'Present 1 brief realistic ${config.jobRole} scenario and ask how they would handle it.';
      return;
    }
    _currentTopic = _remainingTopics.first;
    _latestTurnNote =
        'Acknowledge briefly without praise and ask 1 clear question on $_currentTopic without repeating past questions.';
  }

  void _markTopicCovered(String topic) {
    if (topic.isEmpty) return;
    _remainingTopics.remove(topic);
    if (!_coveredTopics.contains(topic)) {
      _coveredTopics.add(topic);
    }
  }

  void _extractAskedQuestions(String aiText) {
    final matches = RegExp(r'[^.?!]*\?').allMatches(aiText);
    for (final m in matches) {
      final q = m.group(0)?.trim() ?? '';
      if (q.isNotEmpty && !_askedQuestions.contains(q)) {
        _askedQuestions.add(q);
      }
    }
  }

  void _recordCandidateFact(String text) {
    final clean = sanitizePromptField(text);
    if (clean.split(RegExp(r'\s+')).length < 4) return;
    final snippet = _truncateWords(clean, 14);
    if (_candidateFacts.length >= 8) {
      _candidateFacts.removeAt(2);
    }
    _candidateFacts.add(snippet);
  }

  /// Returns the recent window of messages (chunk-trimmed from 20 down to 12
  /// messages so history stays 6-10 exchanges while keeping KV prefixes intact).
  List<Map<String, String>> buildRecentMessages(String currentUserInput) {
    final cleanInput = sanitizePromptField(currentUserInput);
    final windowSource = _computeWindowSlice(_turns);

    final messages = <Map<String, String>>[];
    for (final item in windowSource) {
      final c = sanitizePromptField(item.text);
      if (c.isEmpty) continue;
      messages.add({
        'role': item.isAi ? 'assistant' : 'user',
        'content': c,
      });
    }

    if (messages.isEmpty ||
        messages.last['role'] != 'user' ||
        messages.last['content'] != cleanInput) {
      messages.add({'role': 'user', 'content': cleanInput});
    }
    return messages;
  }

  /// Appends [currentUserInput] (plus optional compact [turnDirective]) to the
  /// append-only wire history, advancing [_wireTrimAnchor] only in blocks of 8
  /// when history exceeds 20 messages so every prior message byte remains cached.
  List<Map<String, String>> buildWireMessages(
    String currentUserInput, {
    String? turnDirective,
  }) {
    final cleanInput = sanitizePromptField(currentUserInput);
    final wireContent = (turnDirective != null && turnDirective.trim().isNotEmpty)
        ? '$cleanInput\n(${turnDirective.trim()})'
        : cleanInput;

    if (_wireTurns.isNotEmpty && _wireTurns.last['role'] == 'user') {
      // Retry on failed turn replaces pending user entry instead of duplicating.
      _wireTurns[_wireTurns.length - 1] = {
        'role': 'user',
        'content': wireContent,
      };
    } else {
      _wireTurns.add({'role': 'user', 'content': wireContent});
    }

    if (_wireTurns.length - _wireTrimAnchor > recentMessageLimit) {
      _wireTrimAnchor = _wireTurns.length - trimKeepMessages;
    }

    return List<Map<String, String>>.from(
      _wireTurns.sublist(_wireTrimAnchor),
    );
  }

  List<TranscriptMessage> _computeWindowSlice(List<TranscriptMessage> source) {
    if (source.length <= recentMessageLimit) return List<TranscriptMessage>.from(source);
    final overflow = source.length - recentMessageLimit;
    // Snap trim index down to multiples of (recentMessageLimit - trimKeepMessages)
    const step = recentMessageLimit - trimKeepMessages; // 8
    final blocks = (overflow + step - 1) ~/ step;
    final startIdx = math.min(blocks * step, math.max(0, source.length - trimKeepMessages));
    return source.sublist(startIdx);
  }

  /// Compact single-line summary of structured session state for the end of
  /// the prompt (keeps the static system prompt prefix intact for caching).
  String formatCompactNotes() {
    final parts = <String>[_latestTurnNote];
    if (_askedQuestions.isNotEmpty) {
      final recentQs = _askedQuestions
          .skip(math.max(0, _askedQuestions.length - 4))
          .map((q) => _truncateWords(q, 10))
          .join(' | ');
      parts.add('Already asked: $recentQs');
    }
    if (_backgroundSummary.isNotEmpty) {
      parts.add('Earlier context: $_backgroundSummary');
    } else if (_turns.length > recentMessageLimit && _candidateFacts.isNotEmpty) {
      parts.add('Earlier candidate facts: ${_candidateFacts.take(3).join("; ")}');
    }
    if (_strengths.isNotEmpty) {
      parts.add('Strengths: ${_strengths.last}');
    }
    if (_gaps.isNotEmpty) {
      parts.add('Gaps: ${_gaps.last}');
    }
    return sanitizePromptField(parts.join(' '));
  }

  void _scheduleBackgroundSummaryIfNeeded(
    AiClient? aiClient,
    AiCancellationHandle? cancelHandle,
  ) {
    if (_turns.length <= recentMessageLimit) return;
    final trimCount = _turns.length - recentMessageLimit;
    if (trimCount <= _summarizedCount) return;

    final older = _turns.sublist(0, trimCount);
    // Always maintain immediate deterministic fallback
    _backgroundSummary = _buildDeterministicSummary(older);
    _summarizedCount = trimCount;

    // Batch background LLM summarization (every 4+ newly trimmed messages) so it
    // never competes with CPU/rate limits on consecutive turns.
    if (aiClient == null || _isSummarizing || (trimCount - _llmSummarizedCount) < 4) {
      return;
    }
    _llmSummarizedCount = trimCount;
    _isSummarizing = true;

    final transcriptChunk = older
        .map((m) => '${m.isAi ? "I" : "C"}: ${_truncateWords(m.text, 24)}')
        .join('\n');

    unawaited(() async {
      try {
        final summary = await aiClient.completeInBackground(
          AiChatRequest(
            systemPrompt:
                'Summarize these older interview turns into 2 short plain-text sentences preserving covered topics, questions asked, and concrete candidate facts.',
            messages: [
              {'role': 'user', 'content': transcriptChunk},
            ],
            temperature: 0.2,
            maxTokens: 90,
            disableReasoning: true,
            receiveTimeout: const Duration(seconds: 10),
          ),
          cancelHandle: cancelHandle,
        );
        if (summary != null && summary.isNotEmpty) {
          _backgroundSummary = sanitizePromptField(summary);
        }
      } finally {
        _isSummarizing = false;
      }
    }());
  }

  static String _buildDeterministicSummary(List<TranscriptMessage> older) {
    final qs = <String>[];
    final ans = <String>[];
    for (final m in older) {
      final clean = sanitizePromptField(m.text);
      if (clean.isEmpty) continue;
      if (m.isAi) {
        final qMatch = RegExp(r'[^.?!]*\?').firstMatch(clean);
        qs.add(_truncateWords((qMatch?.group(0) ?? clean).trim(), 9));
      } else {
        ans.add(_truncateWords(clean, 12));
      }
    }
    final parts = <String>[];
    if (qs.isNotEmpty) parts.add('Asked: ${qs.take(3).join("; ")}.');
    if (ans.isNotEmpty) parts.add('Candidate shared: ${ans.take(3).join("; ")}.');
    return parts.join(' ');
  }

  static String _truncateWords(String text, int maxWords) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length <= maxWords) return text;
    return words.take(maxWords).join(' ');
  }
}
