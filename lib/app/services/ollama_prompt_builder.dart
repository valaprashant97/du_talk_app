import '../data/enums/practice_enums.dart';
import '../data/models/transcript_message.dart';

/// Builds compact pipe-delimited prompts, deterministic greetings, sliding-window
/// message histories, full-session question ledgers, and evaluation headers
/// tailored for the fine-tuned `darshan-interviewer-v2` Ollama model.
class OllamaPromptBuilder {
  OllamaPromptBuilder._();

  static const int maxHistoryTurns = 6;
  static const String defaultOllamaModel = 'darshan-interviewer-v2';
  static const String defaultOllamaEndpoint = 'http://localhost:11434/api/chat';

  /// Computes a deterministic time-of-day greeting in Dart:
  /// - 05:00-11:59 -> `Good morning`
  /// - 12:00-16:59 -> `Good afternoon`
  /// - 17:00-21:59 -> `Good evening`
  /// - otherwise   -> `Hello`
  static String computeTimeOfDayGreeting([DateTime? now]) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 17) return 'Good afternoon';
    if (hour >= 17 && hour < 22) return 'Good evening';
    return 'Hello';
  }

  static String _sanitizeField(String? value, String fallback) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return fallback;
    return trimmed.replaceAll('|', '/').replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Builds the exact single-line pipe-delimited system header for Interview Mode.
  static String buildInterviewSystemHeader({
    DateTime? now,
    String? type,
    String? eduCourse,
    String? role,
    String? company,
    String? experience,
    List<String> skills = const [],
    String? difficulty,
    String? language,
  }) {
    final greeting = computeTimeOfDayGreeting(now);
    final skillsStr = skills
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .join(', ');

    return 'Mode: Interview'
        ' | Greeting: $greeting'
        ' | Type: ${_sanitizeField(type, 'Technical')}'
        ' | Edu: ${_sanitizeField(eduCourse, 'B.Tech (CSE)')}'
        ' | Role: ${_sanitizeField(role, 'Software Engineer')}'
        ' | Company: ${_sanitizeField(company, 'General')}'
        ' | Exp: ${_sanitizeField(experience, 'Fresher')}'
        ' | Skills: ${_sanitizeField(skillsStr, 'Flutter, Dart')}'
        ' | Diff: ${_sanitizeField(difficulty, 'Intermediate')}'
        ' | Lang: ${_sanitizeField(language, 'English')}';
  }

  /// Builds the exact single-line pipe-delimited system header for Conversation Mode.
  static String buildConversationSystemHeader({
    DateTime? now,
    String? topic,
    String? personality,
    String? style,
    String? goal,
    String? correctionMode,
    String? responseStyle,
    String? difficulty,
    String? language,
  }) {
    final greeting = computeTimeOfDayGreeting(now);

    return 'Mode: Conversation'
        ' | Greeting: $greeting'
        ' | Topic: ${_sanitizeField(topic, 'Daily Life')}'
        ' | Personality: ${_sanitizeField(personality, 'Friendly')}'
        ' | Style: ${_sanitizeField(style, 'Normal Conversation')}'
        ' | Goal: ${_sanitizeField(goal, 'Fluency & Confidence')}'
        ' | Correction: ${_sanitizeField(correctionMode, 'Correct Important Mistakes')}'
        ' | ResponseStyle: ${_sanitizeField(responseStyle, 'Natural Conversation')}'
        ' | Diff: ${_sanitizeField(difficulty, 'Intermediate')}'
        ' | Lang: ${_sanitizeField(language, 'English')}';
  }

  /// Extracts every question or prompt from all prior assistant turns across
  /// the entire session, preserving chronological order without duplicates.
  /// Captures all `?`-ending questions as well as imperative prompts when an
  /// assistant turn has no `?`.
  static List<String> extractAskedQuestions(List<TranscriptMessage> history) {
    final seen = <String>{};
    final questions = <String>[];

    for (final msg in history) {
      if (!msg.isAi) continue;
      final text = msg.text.trim();
      if (text.isEmpty) continue;

      if (text.contains('?')) {
        final matches = RegExp(r'[^.!?\n]+\?').allMatches(text);
        for (final match in matches) {
          final q =
              match.group(0)?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
          if (q.isNotEmpty && seen.add(q.toLowerCase())) {
            questions.add(q);
          }
        }
      } else {
        final sentences = text
            .split(RegExp(r'(?<=[.!])\s+|\n+'))
            .map((s) => s.replaceAll(RegExp(r'\s+'), ' ').trim())
            .where((s) => s.isNotEmpty)
            .toList();
        if (sentences.isNotEmpty) {
          final promptSentence = sentences.last;
          if (seen.add(promptSentence.toLowerCase())) {
            questions.add(promptSentence);
          }
        }
      }
    }

    return questions;
  }

  /// Appends `\nAlready Asked (Do not repeat): <Q1> | <Q2> | ...` to [systemHeader]
  /// when prior assistant turns contain questions.
  static String appendQuestionLedger(
    String systemHeader,
    List<TranscriptMessage> fullHistory,
  ) {
    final asked = extractAskedQuestions(fullHistory);
    if (asked.isEmpty) return systemHeader;
    return '$systemHeader\nAlready Asked (Do not repeat): ${asked.join(' | ')}';
  }

  static const List<String> _refusalPatterns = [
    "don't want to",
    'dont want to',
    'do not want to',
    'will not give',
    "won't give",
    'wont give',
    'will not answer',
    "won't answer",
    'wont answer',
    'not going to answer',
    'not going to tell',
    'prefer not to',
    'rather not',
    'no comment',
    'skip this',
    'next question',
    'pass this',
    "can't tell",
    'cannot tell',
    'nothing to say',
    'not interested',
  ];

  /// Detects when the user declines, refuses, or skips answering the previous question.
  static bool isRefusalOrSkipInput(String input) {
    final lower = input.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (lower.isEmpty) return false;
    if (lower == 'skip' || lower == 'pass' || lower == 'no' || lower == 'none') {
      return true;
    }
    return _refusalPatterns.any(lower.contains);
  }

  static const Set<String> _similarityStopWords = {
    'a', 'an', 'the', 'and', 'or', 'but', 'is', 'are', 'was', 'were', 'be',
    'been', 'being', 'to', 'of', 'in', 'on', 'at', 'by', 'for', 'with',
    'about', 'as', 'into', 'what', 'how', 'why', 'when', 'where', 'which',
    'who', 'whom', 'can', 'could', 'will', 'would', 'should', 'do', 'does',
    'did', 'have', 'has', 'had', 'you', 'your', 'yours', 'me', 'my', 'we',
    'us', 'our', 'tell', 'explain', 'describe', 'share', 'give', 'walk',
    'through', 'please', 'briefly', 'more', 'detail', 'detailed', 'example',
    'examples', 'usually', 'typically', 'approach', 'handle', 'manage',
  };

  static Set<String> _contentTokens(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2 && !_similarityStopWords.contains(w))
        .toSet();
  }

  /// Checks whether [candidateReply] repeats or closely paraphrases any prior
  /// assistant turn across [fullHistory]. Returns the matched prior question or `null`.
  static String? findDuplicateAskedQuestion(
    String candidateReply,
    List<TranscriptMessage> fullHistory, {
    double overlapThreshold = 0.60,
  }) {
    final asked = extractAskedQuestions(fullHistory);
    if (asked.isEmpty) return null;

    // Focus comparison on the question/prompt portion of candidateReply
    final candidateQuestion = candidateReply.contains('?')
        ? (RegExp(r'[^.!?\n]+\?').firstMatch(candidateReply)?.group(0) ??
            candidateReply)
        : candidateReply;
    final normCandidate =
        candidateQuestion.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    final candTokens = _contentTokens(candidateQuestion);

    for (final prev in asked) {
      final normPrev =
          prev.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
      if (normPrev == normCandidate) return prev;

      if (candTokens.length < 2) continue;
      final prevTokens = _contentTokens(prev);
      if (prevTokens.length < 2) continue;

      final intersection = candTokens.intersection(prevTokens).length;
      final minSize = candTokens.length < prevTokens.length
          ? candTokens.length
          : prevTokens.length;
      final unionSize = candTokens.union(prevTokens).length;

      final overlapCoeff = intersection / minSize;
      final jaccard = intersection / unionSize;
      if (overlapCoeff >= overlapThreshold || jaccard >= 0.5) {
        return prev;
      }
    }
    return null;
  }

  /// Picks a candidate skill/topic from [candidates] that has not yet been
  /// mentioned in prior assistant turns, or falls back cleanly.
  static String pickNextUnusedFocus(
    List<String> candidates,
    List<TranscriptMessage> fullHistory, {
    String fallback = 'a different real-world scenario',
  }) {
    if (candidates.isEmpty) return fallback;
    final askedText = fullHistory
        .where((m) => m.isAi)
        .map((m) => m.text.toLowerCase())
        .join(' ');
    for (final item in candidates) {
      final clean = item.trim();
      if (clean.isEmpty) continue;
      if (!askedText.contains(clean.toLowerCase())) {
        return clean;
      }
    }
    final idx = fullHistory.where((m) => m.isAi).length % candidates.length;
    return candidates[idx];
  }

  /// Builds the sliding-window message list (up to [maxHistoryTurns], default 6)
  /// for fast CPU prompt evaluation while preserving full history in memory/DB.
  static List<Map<String, String>> buildSlidingWindowMessages(
    List<TranscriptMessage> fullHistory, {
    int maxTurns = maxHistoryTurns,
    String? currentUserInput,
  }) {
    final mapped = <Map<String, String>>[];
    for (final item in fullHistory) {
      final content = item.text.trim();
      if (content.isEmpty) continue;
      mapped.add({
        'role': item.isAi ? 'assistant' : 'user',
        'content': content,
      });
    }

    final trimmedInput = currentUserInput?.trim() ?? '';
    if (trimmedInput.isNotEmpty &&
        (mapped.isEmpty ||
            mapped.last['role'] != 'user' ||
            mapped.last['content'] != trimmedInput)) {
      mapped.add({'role': 'user', 'content': trimmedInput});
    }

    if (mapped.length > maxTurns) {
      return mapped.sublist(mapped.length - maxTurns);
    }
    return mapped;
  }

  /// Builds the exact single-line pipe-delimited evaluation system header.
  static String buildEvaluationSystemHeader({
    required PracticeModule module,
    String? role,
    String? interviewType,
    String? company,
    String? topic,
    String? personality,
    String? style,
    String? goal,
    String? difficulty,
    String? language,
  }) {
    if (module == PracticeModule.mockInterview) {
      return 'Mode: Evaluate_Interview'
          ' | Role: ${_sanitizeField(role, 'Software Engineer')}'
          ' | Type: ${_sanitizeField(interviewType, 'Technical')}'
          ' | Company: ${_sanitizeField(company, 'General')}'
          ' | Diff: ${_sanitizeField(difficulty, 'Intermediate')}';
    }

    return 'Mode: Evaluate_Conversation'
        ' | Topic: ${_sanitizeField(topic, 'Daily Life')}'
        ' | Personality: ${_sanitizeField(personality, 'Friendly')}'
        ' | Style: ${_sanitizeField(style, 'Normal Conversation')}'
        ' | Goal: ${_sanitizeField(goal, 'Fluency & Confidence')}'
        ' | Diff: ${_sanitizeField(difficulty, 'Intermediate')}'
        ' | Lang: ${_sanitizeField(language, 'English')}';
  }

  /// Builds the user content `Transcript:\n<full_transcript>` for evaluation.
  static String buildEvaluationUserContent(
    List<TranscriptMessage> transcriptHistory,
  ) {
    final transcript = transcriptHistory
        .where((m) => m.text.trim().isNotEmpty)
        .map((m) => '${m.isAi ? 'Assistant' : 'User'}: ${m.text.trim()}')
        .join('\n');
    return 'Transcript:\n$transcript';
  }

  /// Sanitizes a model reply before speaking or displaying:
  /// - Strips `<think>...</think>` blocks
  /// - Strips stray markdown (`**`, `*`, `#`)
  /// - Trims anything after the first `?` so at most one question is asked per turn.
  static String sanitizeModelReply(String rawText) {
    var cleaned = rawText.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '');
    cleaned = cleaned.replaceAll(RegExp(r'<think>[\s\S]*$'), '');
    cleaned = cleaned
        .replaceAll('**', '')
        .replaceAll('*', '')
        .replaceAll(RegExp(r'#+'), '');

    final qIndex = cleaned.indexOf('?');
    if (qIndex != -1) {
      cleaned = cleaned.substring(0, qIndex + 1);
    }

    cleaned = cleaned.replaceAll(RegExp(r'[ \t]+'), ' ');
    cleaned = cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();

    if (cleaned.isEmpty && rawText.trim().isNotEmpty) {
      var fallback = rawText
          .replaceAll('<think>', '')
          .replaceAll('</think>', '')
          .replaceAll('**', '')
          .replaceAll('*', '')
          .replaceAll('#', '')
          .trim();
      final fbQ = fallback.indexOf('?');
      if (fbQ != -1) {
        fallback = fallback.substring(0, fbQ + 1);
      }
      return fallback.trim();
    }

    return cleaned;
  }
}

/// Incremental buffer that parses streamed tokens, strips markdown/reasoning tags,
/// stops emitting after the first `?`, and yields complete sentences on `.`, `?`, `!`.
class OllamaSentenceStreamBuffer {
  final StringBuffer _pending = StringBuffer();
  final StringBuffer _fullReply = StringBuffer();
  bool _inThinkTag = false;
  bool _reachedQuestionBoundary = false;

  bool get reachedQuestionBoundary => _reachedQuestionBoundary;
  String get fullSanitizedReply =>
      OllamaPromptBuilder.sanitizeModelReply(_fullReply.toString());

  /// Feeds a streamed token delta and returns 0 or more complete sanitized sentences.
  List<String> addChunk(String delta) {
    if (_reachedQuestionBoundary || delta.isEmpty) return const [];

    final filtered = _stripThinkAndMarkdown(delta);
    if (filtered.isEmpty) return const [];

    final emitted = <String>[];

    for (int i = 0; i < filtered.length; i++) {
      final ch = filtered[i];
      _pending.write(ch);
      _fullReply.write(ch);

      if (ch == '?') {
        _reachedQuestionBoundary = true;
        final sentence = _flushPending();
        if (sentence.isNotEmpty) emitted.add(sentence);
        break;
      }

      if (ch == '!') {
        final sentence = _flushPending();
        if (sentence.isNotEmpty) emitted.add(sentence);
      } else if (ch == '.') {
        // Avoid splitting mid-decimal or mid-ellipsis if next char is digit/dot
        final nextChar = (i + 1 < filtered.length) ? filtered[i + 1] : null;
        if (nextChar == null ||
            nextChar == ' ' ||
            nextChar == '\n' ||
            nextChar == '\t') {
          final currentPending = _pending.toString().trim();
          // Avoid splitting common abbreviations like e.g. / i.e. / Mr. / Dr.
          if (!_isAbbreviationEnding(currentPending)) {
            final sentence = _flushPending();
            if (sentence.isNotEmpty) emitted.add(sentence);
          }
        }
      }
    }

    return emitted;
  }

  /// Flushes any trailing incomplete sentence when the stream finishes.
  String? flushRemainder() {
    if (_reachedQuestionBoundary) {
      _pending.clear();
      return null;
    }
    final rem = _flushPending();
    return rem.isEmpty ? null : rem;
  }

  String _flushPending() {
    final text = OllamaPromptBuilder.sanitizeModelReply(_pending.toString());
    _pending.clear();
    return text;
  }

  String _stripThinkAndMarkdown(String input) {
    var s = input;
    if (_inThinkTag) {
      final closeIdx = s.indexOf('</think>');
      if (closeIdx == -1) return '';
      s = s.substring(closeIdx + '</think>'.length);
      _inThinkTag = false;
    }

    while (true) {
      final openIdx = s.indexOf('<think>');
      if (openIdx == -1) break;
      final closeIdx = s.indexOf('</think>', openIdx);
      if (closeIdx == -1) {
        s = s.substring(0, openIdx);
        _inThinkTag = true;
        break;
      }
      s = s.substring(0, openIdx) + s.substring(closeIdx + '</think>'.length);
    }

    return s.replaceAll('**', '').replaceAll('*', '').replaceAll('#', '');
  }

  bool _isAbbreviationEnding(String text) {
    final lower = text.toLowerCase();
    return lower.endsWith('e.g.') ||
        lower.endsWith('i.e.') ||
        lower.endsWith('mr.') ||
        lower.endsWith('mrs.') ||
        lower.endsWith('ms.') ||
        lower.endsWith('dr.') ||
        lower.endsWith('etc.');
  }
}
