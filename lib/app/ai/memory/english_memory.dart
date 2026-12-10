import 'dart:async';
import 'dart:math' as math;
import '../../data/enums/practice_enums.dart';
import '../../data/models/transcript_message.dart';
import '../ai_client.dart';
import '../configs/english_config.dart';
import '../configs/interview_config.dart' show sanitizePromptField;

/// Self-contained state and rolling memory for the English Conversation agent.
class EnglishMemory {
  /// Chunked 6-10 exchange window so normal 10-turn chats never shift array indices.
  static const int recentMessageLimit = 22;
  static const int trimKeepMessages = 14;

  final EnglishConfig config;
  final List<TranscriptMessage> _turns = [];
  final List<Map<String, String>> _wireTurns = [];
  final List<String> _sharedFacts = [];

  bool _lastReplyEndedWithQuestion = false;
  int _aiReplyCount = 0;
  int _questionReplyCount = 0;
  String _currentSubject;
  String _backgroundSummary = '';
  int _summarizedCount = 0;
  int _llmSummarizedCount = 0;
  int _wireTrimAnchor = 0;
  bool _isSummarizing = false;

  EnglishMemory(this.config) : _currentSubject = config.topic;

  bool get lastReplyEndedWithQuestion => _lastReplyEndedWithQuestion;
  int get aiReplyCount => _aiReplyCount;
  int get questionReplyCount => _questionReplyCount;
  String get currentSubject => _currentSubject;
  List<String> get sharedFacts => List.unmodifiable(_sharedFacts);
  String get backgroundSummary => _backgroundSummary;
  List<TranscriptMessage> get allTurns => List.unmodifiable(_turns);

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
        _aiReplyCount++;
        final endedQ = msg.text.trimRight().endsWith('?');
        if (endedQ) _questionReplyCount++;
        _lastReplyEndedWithQuestion = endedQ;
      } else {
        _extractSharedFact(msg.text);
      }
    }
  }

  void reset() {
    _turns.clear();
    _wireTurns.clear();
    _sharedFacts.clear();
    _lastReplyEndedWithQuestion = false;
    _aiReplyCount = 0;
    _questionReplyCount = 0;
    _currentSubject = config.topic;
    _backgroundSummary = '';
    _summarizedCount = 0;
    _llmSummarizedCount = 0;
    _wireTrimAnchor = 0;
    _isSummarizing = false;
  }

  void recordOpeningTrigger(String wireTrigger) {
    final clean = wireTrigger.trim();
    if (clean.isEmpty) return;
    if (_wireTurns.isEmpty) {
      _wireTurns.add({'role': 'user', 'content': clean});
    }
  }

  /// Detects in code whether the student explicitly asked a question or asked
  /// for direction/topics to talk about.
  static bool studentWantsDirection(String userInput) {
    final trimmed = userInput.trim();
    final lower = trimmed.toLowerCase();
    if (trimmed.endsWith('?')) return true;
    return RegExp(
      r'\b(what should we talk|what do you think|any ideas|suggest a topic|ask me|your opinion|what about you|how about you|can you help me choose|not sure what to say)\b',
    ).hasMatch(lower);
  }

  /// Returns true when code requires the next reply NOT to end with a question.
  bool shouldSuppressQuestionForNextTurn(String userInput) {
    if (studentWantsDirection(userInput)) {
      return false;
    }
    // Strict rule: if last reply ended with a question, do not ask one now
    if (_lastReplyEndedWithQuestion) {
      return true;
    }
    // Also guard question ratio so across a conversation <= half end in a question
    if (_aiReplyCount >= 2 &&
        (_questionReplyCount / _aiReplyCount) >= 0.5 &&
        config.conversationStyle.name != 'askQuestions') {
      return true;
    }
    return false;
  }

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

    _extractSharedFact(clean);
    _detectSubjectShift(clean);
    _scheduleBackgroundSummaryIfNeeded(aiClient, backgroundCancel);
  }

  /// Stores ONLY the visible/spoken text the student actually saw or heard,
  /// and tracks [lastReplyEndedWithQuestion] directly from it.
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

    _aiReplyCount++;
    final endedQ = clean.endsWith('?');
    if (endedQ) _questionReplyCount++;
    _lastReplyEndedWithQuestion = endedQ;
  }

  void _extractSharedFact(String text) {
    final clean = sanitizePromptField(text);
    final words = clean.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length < 4) return;
    final snippet = _truncateWords(clean, 14);
    // Preserve earliest anchor details (indices 0..1) so Turn-1 facts never get
    // evicted mid-conversation during long sessions.
    if (_sharedFacts.length >= 8) {
      _sharedFacts.removeAt(2);
    }
    _sharedFacts.add(snippet);
  }

  /// Detects clear spoken grammar/tense/agreement slips while ignoring STT
  /// capitalization and punctuation.
  static bool hasClearSpokenGrammarSlip(String text) {
    final lower = text.toLowerCase();
    return RegExp(
      r'\b(buyed|eated|goed|comed|waked|broken\b(?<!is broken|was broken)|do not likes|does not likes|i goes|i eating|he eat\b|she make\b|friend\s+\w+\s+make\b|every days|it make me|i was watch|am waking up.*every)\b',
    ).hasMatch(lower) ||
        RegExp(r'\byesterday\s+i\s+(go|come|eat|buy|make|watch|take)\b').hasMatch(lower);
  }

  void _detectSubjectShift(String text) {
    final lower = text.toLowerCase();
    final match = RegExp(
      r'\b(?:talk about|switch to|actually|by the way|speaking of)\s+([a-z0-9\s]{3,35})',
    ).firstMatch(lower);
    if (match != null && match.group(1) != null) {
      final shifted = sanitizePromptField(match.group(1)!);
      if (shifted.isNotEmpty) {
        _currentSubject = shifted;
      }
    }
  }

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

  /// Append-only wire messages with chunked trimming (window 12..20 messages)
  /// so prior conversation prefixes remain KV-cached across live turns.
  List<Map<String, String>> buildWireMessages(
    String currentUserInput, {
    String? turnDirective,
  }) {
    final cleanInput = sanitizePromptField(currentUserInput);
    final wireContent = (turnDirective != null && turnDirective.trim().isNotEmpty)
        ? '$cleanInput\n(${turnDirective.trim()})'
        : cleanInput;

    if (_wireTurns.isNotEmpty && _wireTurns.last['role'] == 'user') {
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
    const step = recentMessageLimit - trimKeepMessages;
    final blocks = (overflow + step - 1) ~/ step;
    final startIdx = math.min(blocks * step, math.max(0, source.length - trimKeepMessages));
    return source.sublist(startIdx);
  }

  String formatCompactTurnState(String userInput) {
    final parts = <String>[];
    if (_currentSubject != config.topic) {
      parts.add('Topic shifted to $_currentSubject.');
    }
    if (config.correctionMode == CorrectionMode.everyMistake ||
        (config.correctionMode == CorrectionMode.importantMistakes &&
            hasClearSpokenGrammarSlip(userInput))) {
      parts.add(
        'Correction cue: respond to meaning first, then briefly give 1 kind grammar fix for any clear error (e.g. past tense or verb form); ignore STT punctuation/capitalization.',
      );
    }
    if (shouldSuppressQuestionForNextTurn(userInput)) {
      parts.add(
        'Do NOT ask a question or end with "?" in this reply; respond with a natural reaction, opinion, or relatable comment.',
      );
    }
    final askingRecall = RegExp(
      r'\b(remember|recall|earlier|start|mentioned|forgot|what was|did i say)\b',
    ).hasMatch(userInput.toLowerCase());
    if (askingRecall && _sharedFacts.isNotEmpty) {
      parts.add('Earlier details shared by student: ${_sharedFacts.take(3).join("; ")}.');
    } else if (_wireTrimAnchor > 0 || _turns.length > recentMessageLimit) {
      if (_backgroundSummary.isNotEmpty) {
        parts.add('Earlier: $_backgroundSummary');
      } else if (_sharedFacts.isNotEmpty) {
        parts.add('Earlier facts shared by student: ${_sharedFacts.take(4).join("; ")}');
      }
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
    _backgroundSummary = _buildDeterministicSummary(older);
    _summarizedCount = trimCount;

    if (aiClient == null ||
        _isSummarizing ||
        (trimCount - _llmSummarizedCount) < 4) {
      return;
    }
    _llmSummarizedCount = trimCount;
    _isSummarizing = true;

    final transcriptChunk = older
        .map((m) => '${m.isAi ? "Partner" : "Student"}: ${_truncateWords(m.text, 24)}')
        .join('\n');

    unawaited(() async {
      try {
        final summary = await aiClient.completeInBackground(
          AiChatRequest(
            systemPrompt:
                'Summarize these older conversation turns into 2 short plain-text sentences keeping personal details, preferences, and topics mentioned by the student.',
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
    final shared = <String>[];
    for (final m in older) {
      if (!m.isAi) {
        final clean = sanitizePromptField(m.text);
        if (clean.isNotEmpty) shared.add(_truncateWords(clean, 14));
      }
    }
    if (shared.isEmpty) return '';
    return 'Student earlier shared: ${shared.take(4).join("; ")}.';
  }

  static String _truncateWords(String text, int maxWords) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length <= maxWords) return text;
    return words.take(maxWords).join(' ');
  }
}
