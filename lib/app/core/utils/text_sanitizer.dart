/// Utility that strips emojis, markdown, stage directions, placeholders,
/// robotic filler openers, and unsupported symbols from AI and user text
/// before saving to SQLite, rendering in UI, or passing to TTS.
class TextSanitizer {
  TextSanitizer._();

  /// Unicode emoji, pictograph, symbol, flag, variation selector, ZWJ, and skin-tone pattern.
  static final RegExp _emojiAndPictographRegex = RegExp(
    r'[\d#*]\u{FE0F}?\u{20E3}'
    r'|[\u{1F600}-\u{1F64F}]'
    r'|[\u{1F300}-\u{1F5FF}]'
    r'|[\u{1F680}-\u{1F6FF}]'
    r'|[\u{1F700}-\u{1F77F}]'
    r'|[\u{1F780}-\u{1F7FF}]'
    r'|[\u{1F800}-\u{1F8FF}]'
    r'|[\u{1F900}-\u{1F9FF}]'
    r'|[\u{1FA00}-\u{1FAFF}]'
    r'|[\u{1F1E0}-\u{1F1FF}]'
    r'|[\u{1F170}-\u{1F251}]'
    r'|[\u{1F000}-\u{1F0FF}]'
    r'|[\u{2600}-\u{26FF}]'
    r'|[\u{2700}-\u{27BF}]'
    r'|[\u{2300}-\u{23FF}]'
    r'|[\u{2B00}-\u{2BFF}]'
    r'|[\u{2190}-\u{21FF}]'
    r'|[\u{25A0}-\u{25FF}]'
    r'|[\u{FE00}-\u{FE0F}]'
    r'|[\u{200B}-\u{200F}\u{202A}-\u{202E}\u{FEFF}]'
    r'|[\u{20E3}]'
    r'|[\u{E0020}-\u{E007F}]'
    r'|[\u{3030}\u{303D}\u{3297}\u{3299}\u{00A9}\u{00AE}\u{2122}]',
    unicode: true,
  );

  /// Stage-direction / tone / action keywords frequently emitted by LLMs in `(...)` or `*...*`.
  static final RegExp _stageCueKeywordRegex = RegExp(
    r'\b(?:'
    r'warmly|professionally|friendly|softly|gently|calmly|politely|seriously|'
    r'cheerfully|enthusiastically|encouragingly|thoughtfully|excitedly|happily|'
    r'kindly|casually|formally|empathetically|curiously|confidently|patiently|'
    r'smiles?|smiling|nods?|nodding|laughs?|laughing|chuckles?|chuckling|'
    r'sighs?|sighing|pauses?|pausing|grins?|grinning|waves?|waving|winks?|'
    r'clears?\s+throat|leans?\s+(?:in|forward)|takes?\s+a\s+breath|'
    r'tone|voice|beat|aside|stage\s+direction|action|in\s+a\s+\w+\s+(?:tone|voice)|'
    r'insert\s+\w+|your\s+(?:name|title|company)|candidate\s+name|company\s+name|'
    r'placeholder|blank_audio|inaudible|silence|music|no_speech'
    r')\b',
    caseSensitive: false,
  );

  /// Detects unresolved placeholder tokens in raw AI responses.
  static final RegExp _placeholderPatternRegex = RegExp(
    r'\[[^\]]{1,60}\]|\{\{[^}]{1,60}\}\}|\{[A-Za-z_][A-Za-z0-9_ ]{0,40}\}|<(?:[A-Za-z_][A-Za-z0-9_ ]{1,40})>',
  );

  /// Allowed characters in clean sanitized output:
  /// Unicode letters, combining marks (preserves Hindi/Gujarati vowel signs), digits,
  /// whitespace, and normal spoken punctuation (. , ? ! ' - : ").
  static final RegExp _unsupportedCharsRegex = RegExp(
    r'''[^\p{L}\p{M}\p{N}\s.,?!':"\-]''',
    unicode: true,
  );

  /// Matches robotic filler openers at the very start of a reply.
  static final List<RegExp> _leadingFillerOpeners = [
    RegExp(
      r'''^(?:okay|ok|alright|well|now|so)[,!\s]+(?:here we go|let'?s go|let'?s get started|here is (?:your|the|my) (?:first )?question)[.!:,\s-]*''',
      caseSensitive: false,
    ),
    RegExp(
      r'''^(?:here we go|let'?s get started)[.!:,\s-]*''',
      caseSensitive: false,
    ),
    RegExp(
      r'''^(?:sure|certainly|absolutely|of course|definitely|gladly)[!.]\s*''',
      caseSensitive: false,
    ),
    RegExp(
      r'''^(?:sure|certainly|of course),?\s+(?:here(?:'s| is)\b[^.!?]{0,45}[.!:\s-]*)''',
      caseSensitive: false,
    ),
    RegExp(
      r'''^as an (?:ai|artificial intelligence|language model)[^.!?]*[.!?\s]*''',
      caseSensitive: false,
    ),
    RegExp(
      r'''^(?:dutalk ai|interviewer|assistant|coach|partner|ai)\s*:\s*''',
      caseSensitive: false,
    ),
  ];

  /// Returns true if [rawText] contains unresolved template placeholders like `[Name]` or `{{company}}`.
  static bool hasPlaceholderPattern(String rawText) {
    final withoutThink = rawText.replaceAll(
      RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false),
      '',
    );
    return _placeholderPatternRegex.hasMatch(withoutThink);
  }

  /// Sanitizes user-entered or STT-transcribed text before UI display or persistence.
  /// Preserves full user answer length (does not truncate to 2 sentences).
  static String sanitizeUserInput(String rawText) {
    return sanitize(
      rawText,
      enforceSentenceLimit: false,
      stripOpener: false,
    );
  }

  /// Sanitizes [rawText] for storage, UI display, and downstream TTS.
  static String sanitize(
    String rawText, {
    bool enforceSentenceLimit = true,
    bool stripOpener = true,
  }) {
    if (rawText.trim().isEmpty) return '';

    var text = rawText;

    // 1. Strip reasoning blocks (<think>...</think> and unclosed <think>...)
    text = text.replaceAll(
      RegExp(r'<think>[\s\S]*?</think>', caseSensitive: false),
      ' ',
    );
    text = text.replaceAll(
      RegExp(r'<think>[\s\S]*$', caseSensitive: false),
      ' ',
    );

    // 2. Normalize fancy Unicode quotes, dashes, ellipsis, and NBSP to plain ASCII
    text = _normalizeTypography(text);

    // 3. Remove all emojis, pictographs, flags, ZWJ, variation selectors, skin-tone modifiers
    text = text.replaceAll(_emojiAndPictographRegex, '');

    // 4. Convert markdown links/images before bracket removal
    text = text.replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), ' ');
    text = text.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^)]+\)'),
      (m) => m[1]!,
    );

    // 5. Remove markdown code fences, inline code markers, tables, headings, blockquotes, lists
    text = text.replaceAllMapped(
      RegExp(r'```[a-zA-Z0-9_-]*\s*([\s\S]*?)```'),
      (m) => ' ${m[1]!} ',
    );
    text = text.replaceAll('```', ' ');
    text = text.replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m[1]!);
    text = text.replaceAll('`', '');

    // Markdown table separator lines and pipe chars
    text = text.replaceAll(
      RegExp(r'^\s*\|?(?:\s*:?-{2,}:?\s*\|)+\s*:?-{2,}:?\s*\|?\s*$', multiLine: true),
      ' ',
    );
    text = text.replaceAll('|', ' ');

    // Headings, blockquotes, bullets, numbered list markers
    text = text.replaceAll(RegExp(r'^\s*#{1,6}\s+', multiLine: true), '');
    text = text.replaceAll(RegExp(r'^\s*>+\s*', multiLine: true), '');
    text = text.replaceAll(
      RegExp(r'^\s*(?:[-*+•‣◦]|\d+[.)])\s+', multiLine: true),
      ' ',
    );

    // 6. Strip stage cues written inside *...* or _..._ (e.g. *smiles*, *nods warmly*)
    text = text.replaceAllMapped(
      RegExp(r'\*{1,3}([^*\n]{1,60})\*{1,3}'),
      (m) {
        final inner = m[1]!.trim();
        if (_isStageOrActionCue(inner)) return ' ';
        return inner;
      },
    );
    text = text.replaceAllMapped(
      RegExp(r'_{1,2}([^_\n]{1,60})_{1,2}'),
      (m) {
        final inner = m[1]!.trim();
        if (_isStageOrActionCue(inner)) return ' ';
        return inner;
      },
    );
    text = text.replaceAllMapped(RegExp(r'~~([^~]+)~~'), (m) => m[1]!);
    text = text.replaceAll('*', '');
    text = text.replaceAll('_', ' ');

    // 7. Strip <...>, [...], {...} including nested brackets
    text = _stripNestedDelimiters(text, '<', '>');
    text = _stripNestedDelimiters(text, '[', ']');
    text = _stripNestedDelimiters(text, '{', '}');

    // 8. Strip stage directions & placeholders inside (...) including nested parens
    text = _stripStageParentheticals(text);

    // 9. Collapse newlines/whitespace and strip wrapping quotes + robotic openers
    text = text.replaceAll(RegExp(r'\s+"\s+'), ' ');
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    text = _stripWrappingQuotes(text);

    if (stripOpener) {
      text = _stripLeadingFillerOpeners(text);
      text = _stripWrappingQuotes(text);
      text = _stripLeadingFillerOpeners(text);
    }

    // 10. Clean punctuation scars left by removed placeholders/brackets, strip unsupported chars
    text = text.replaceAll(_unsupportedCharsRegex, ' ');
    text = _cleanupPunctuationAndWhitespace(text);
    text = _stripWrappingQuotes(text);
    text = _cleanupPunctuationAndWhitespace(text);

    // 11. Safety net: enforce max 3 sentences (truncate to 2 sentences keeping the '?')
    if (enforceSentenceLimit) {
      text = truncateToMaxSentences(text);
    }

    return text.trim();
  }

  static String _normalizeTypography(String input) {
    return input
        .replaceAll(RegExp(r'[\u201C\u201D\u201E\u201F\u00AB\u00BB]'), '"')
        .replaceAll(RegExp(r'[\u2018\u2019\u201A\u201B\u02BC]'), "'")
        .replaceAll(RegExp(r'[\u2014\u2013\u2212]'), ' - ')
        .replaceAll('\u2026', '...')
        .replaceAll('\u00A0', ' ');
  }

  static bool _isStageOrActionCue(String inner) {
    final trimmed = inner.trim();
    if (trimmed.isEmpty) return true;
    return _stageCueKeywordRegex.hasMatch(trimmed);
  }

  static String _stripNestedDelimiters(
    String input,
    String open,
    String close,
  ) {
    final escOpen = RegExp.escape(open);
    final escClose = RegExp.escape(close);
    final innerRegex = RegExp('$escOpen[^$escOpen$escClose]*$escClose');

    var text = input;
    var previous = '';
    while (text != previous) {
      previous = text;
      text = text.replaceAll(innerRegex, ' ');
    }
    return text.replaceAll(open, ' ').replaceAll(close, ' ');
  }

  static String _stripStageParentheticals(String input) {
    final innerParen = RegExp(r'\(([^()]*)\)');
    var text = input;
    var changed = true;
    while (changed) {
      changed = false;
      text = text.replaceAllMapped(innerParen, (m) {
        final inner = m[1]!.trim();
        final prefix = text.substring(0, m.start).trim();
        final isAtReplyStart = prefix.isEmpty ||
            _leadingFillerOpeners.any((re) => re.hasMatch(prefix) && prefix.replaceFirst(re, '').trim().isEmpty);

        if (inner.isEmpty || isAtReplyStart || _isStageOrActionCue(inner)) {
          changed = true;
          return ' ';
        }
        return m[0]!;
      });
    }
    // Remove any unmatched stray '(' or ')'
    text = text.replaceAll('(', ' ').replaceAll(')', ' ');
    return text;
  }

  static String _stripLeadingFillerOpeners(String input) {
    var text = input.trim();
    for (int pass = 0; pass < 3; pass++) {
      var changed = false;
      for (final pattern in _leadingFillerOpeners) {
        final next = text.replaceFirst(pattern, '').trim();
        if (next != text) {
          text = next;
          changed = true;
        }
      }
      if (!changed) break;
    }
    return text;
  }

  static String _stripWrappingQuotes(String input) {
    var text = input.trim();
    for (int pass = 0; pass < 2; pass++) {
      if (text.length >= 2) {
        if ((text.startsWith('"') && text.endsWith('"')) ||
            (text.startsWith("'") && text.endsWith("'"))) {
          text = text.substring(1, text.length - 1).trim();
          continue;
        }
      }
      // Clean unmatched dangling quote at start or end
      final quoteCount = '"'.allMatches(text).length;
      if (quoteCount == 1) {
        if (text.startsWith('"')) {
          text = text.substring(1).trim();
        } else if (text.endsWith('"')) {
          text = text.substring(0, text.length - 1).trim();
        }
      }
    }
    return text;
  }

  static String _cleanupPunctuationAndWhitespace(String input) {
    var text = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    // Fix orphaned comma before terminal punctuation (e.g. "Good morning, !" -> "Good morning!")
    text = text.replaceAllMapped(RegExp(r',\s*([.!?])'), (m) => m[1]!);
    // Fix whitespace right before punctuation
    text = text.replaceAllMapped(RegExp(r'\s+([,.!?;:])'), (m) => m[1]!);
    // Collapse repeated identical punctuation (except '...')
    text = text.replaceAllMapped(RegExp(r'([,!?;:])\1+'), (m) => m[1]!);
    text = text.replaceAll(RegExp(r'\.{4,}'), '...');
    // Remove leading stray punctuation left behind after stripping opener/placeholder
    text = text.replaceAll(RegExp(r'^[,;:\-\s]+'), '').trim();
    // Collapse multiple spaces again
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  /// Splits [text] into sentences without breaking common abbreviations or decimals.
  static List<String> splitSentences(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return const [];

    // Temporarily protect common abbreviations and decimal numbers
    var protectedText = cleaned.replaceAllMapped(
      RegExp(r'\b(e\.g|i\.e|etc|vs|approx|Mr|Mrs|Ms|Dr|Prof|Jr|Sr|No)\.', caseSensitive: false),
      (m) => '${m[1]}<DOT>',
    );
    protectedText = protectedText.replaceAllMapped(
      RegExp(r'(\d)\.(\d)'),
      (m) => '${m[1]}<DOT>${m[2]}',
    );
    protectedText = protectedText.replaceAll('...', '<ELLIPSIS>');

    final matches = RegExp(r'[^.!?]+(?:[.!?]+|$)').allMatches(protectedText);
    final sentences = <String>[];
    for (final m in matches) {
      final restored = m
          .group(0)!
          .replaceAll('<DOT>', '.')
          .replaceAll('<ELLIPSIS>', '...')
          .trim();
      if (restored.isNotEmpty) {
        sentences.add(restored);
      }
    }
    return sentences;
  }

  /// Safety net: if [text] exceeds 3 sentences, truncates to at most 2 sentences
  /// keeping the sentence ending with '?'.
  static String truncateToMaxSentences(String text) {
    final sentences = splitSentences(text);
    if (sentences.length <= 3) return text.trim();

    final qIndex = sentences.indexWhere((s) => s.trim().endsWith('?'));
    if (qIndex == -1) {
      return '${sentences[0]} ${sentences[1]}'.trim();
    }
    if (qIndex == 0) {
      return sentences[0].trim();
    }
    if (qIndex == 1) {
      return '${sentences[0]} ${sentences[1]}'.trim();
    }
    return '${sentences[0]} ${sentences[qIndex]}'.trim();
  }
}

/// Incremental sanitizer for streaming AI chunks.
///
/// Buffers partial markdown (`**`, `*`, `_`, `` ` ``), partial `<think>`,
/// partial brackets/stage cues (`[...]`, `{...}`, `(...)`), and yields clean
/// complete sentences ready for immediate TTS playback and UI display.
class StreamingTextSanitizer {
  final StringBuffer _rawBuffer = StringBuffer();
  final List<String> _emittedSentences = [];
  int _processedRawLength = 0;

  String get rawText => _rawBuffer.toString();

  bool get detectedPlaceholder => TextSanitizer.hasPlaceholderPattern(rawText);

  List<String> get emittedSentences => List.unmodifiable(_emittedSentences);

  String get currentSanitizedText => _emittedSentences.join(' ').trim();

  /// Returns live sanitized text for incremental UI streaming before the stream
  /// completes, holding back unclosed `<think>` tags or partial delimiters.
  String get currentLiveDisplayText {
    final raw = _rawBuffer.toString();
    if (raw.trim().isEmpty) return '';

    final lower = raw.toLowerCase();
    final openThinkIdx = lower.lastIndexOf('<think>');
    if (openThinkIdx != -1 &&
        lower.indexOf('</think>', openThinkIdx) == -1) {
      final beforeThink = raw.substring(0, openThinkIdx);
      final cleanedBefore = TextSanitizer.sanitize(
        beforeThink,
        enforceSentenceLimit: false,
        stripOpener: _emittedSentences.isEmpty,
      );
      if (_emittedSentences.isEmpty) return cleanedBefore;
      return cleanedBefore.isEmpty
          ? currentSanitizedText
          : '${_emittedSentences.join(' ')} $cleanedBefore'.trim();
    }

    final safeEnd = _computeSafeBoundaryIndex(raw);
    final tailStart = _processedRawLength.clamp(0, safeEnd);
    final tailClean = TextSanitizer.sanitize(
      raw.substring(tailStart, safeEnd),
      enforceSentenceLimit: false,
      stripOpener: _emittedSentences.isEmpty,
    );

    if (_emittedSentences.isEmpty) {
      return tailClean;
    }
    if (tailClean.isEmpty || _emittedSentences.length >= 3) {
      return currentSanitizedText;
    }
    return '${_emittedSentences.join(' ')} $tailClean'.trim();
  }

  /// Feeds a raw streamed token delta and returns any newly completed,
  /// sanitized sentences ready for TTS/display.
  List<String> addChunk(String delta) {
    if (delta.isEmpty) return const [];
    _rawBuffer.write(delta);

    final raw = _rawBuffer.toString();
    // Hold back if inside an unclosed <think> block
    final openThinkIdx = raw.toLowerCase().lastIndexOf('<think>');
    if (openThinkIdx != -1) {
      final closeThinkIdx = raw.toLowerCase().indexOf('</think>', openThinkIdx);
      if (closeThinkIdx == -1) {
        return const [];
      }
    }

    // Hold back if the trailing tail has an unclosed delimiter or markdown span
    final safeEnd = _computeSafeBoundaryIndex(raw);
    if (safeEnd <= _processedRawLength) {
      return const [];
    }

    final safeSlice = raw.substring(_processedRawLength, safeEnd);
    // Only split completed sentences when safeSlice has terminal sentence punctuation followed by whitespace
    final sentenceEndMatches =
        RegExp(r'[.!?]+(?=\s)').allMatches(safeSlice).toList();
    if (sentenceEndMatches.isEmpty) {
      return const [];
    }

    final newlyEmitted = <String>[];
    int sliceCursor = 0;

    for (final match in sentenceEndMatches) {
      final candidateRaw = safeSlice.substring(sliceCursor, match.end);
      // Avoid splitting mid-abbreviation (e.g., "e.g." or "Dr." or "3.")
      if (_endsWithProtectedAbbreviation(candidateRaw)) {
        continue;
      }

      sliceCursor = match.end;
      if (_emittedSentences.length >= 3) {
        continue;
      }

      final cleaned = TextSanitizer.sanitize(
        candidateRaw,
        enforceSentenceLimit: false,
        stripOpener: _emittedSentences.isEmpty,
      );
      if (cleaned.isNotEmpty) {
        _emittedSentences.add(cleaned);
        newlyEmitted.add(cleaned);
      }
    }

    _processedRawLength += sliceCursor;
    return newlyEmitted;
  }

  /// Flushes the remaining streamed buffer at stream completion, applying the
  /// full sanitizer and returning any final sentence(s) not yet spoken.
  ({List<String> finalSentences, String fullSanitizedText}) finish() {
    final raw = _rawBuffer.toString();
    final fullCleanNoLimit = TextSanitizer.sanitize(
      raw,
      enforceSentenceLimit: false,
    );
    if (fullCleanNoLimit.isEmpty) {
      return (finalSentences: const [], fullSanitizedText: '');
    }

    final remainingRaw = _processedRawLength < raw.length
        ? raw.substring(_processedRawLength)
        : '';
    final remainingClean = TextSanitizer.sanitize(
      remainingRaw,
      enforceSentenceLimit: false,
      stripOpener: _emittedSentences.isEmpty,
    );

    final finalSentences = <String>[];
    if (_emittedSentences.isEmpty) {
      // Nothing was emitted incrementally yet; apply full 3-sentence safety limit.
      final cappedFull = TextSanitizer.truncateToMaxSentences(fullCleanNoLimit);
      final split = TextSanitizer.splitSentences(cappedFull);
      if (split.isNotEmpty) {
        finalSentences.addAll(split);
      } else {
        finalSentences.add(cappedFull);
      }
      _emittedSentences.addAll(finalSentences);
      return (
        finalSentences: finalSentences,
        fullSanitizedText: cappedFull,
      );
    }

    if (remainingClean.isNotEmpty && _emittedSentences.length < 3) {
      final split = TextSanitizer.splitSentences(remainingClean);
      for (final s in split) {
        if (_emittedSentences.length >= 3) break;
        _emittedSentences.add(s);
        finalSentences.add(s);
      }
    }

    // Keep fullSanitizedText consistent with sentences already sent to UI/TTS
    final effectiveFull = _emittedSentences.join(' ').trim();
    return (
      finalSentences: finalSentences,
      fullSanitizedText: effectiveFull,
    );
  }

  int _computeSafeBoundaryIndex(String raw) {
    int safeEnd = raw.length;
    final tailStart = raw.length > 100 ? raw.length - 100 : 0;

    // Check unclosed brackets / parens / tags
    for (final pair in const [
      ('[', ']'),
      ('{', '}'),
      ('(', ')'),
      ('<', '>'),
    ]) {
      final lastOpen = raw.lastIndexOf(pair.$1);
      if (lastOpen >= tailStart) {
        final lastClose = raw.lastIndexOf(pair.$2);
        if (lastClose < lastOpen && lastOpen < safeEnd) {
          safeEnd = lastOpen;
        }
      }
    }

    // Check unclosed inline markdown markers (` or * or _)
    final tail = raw.substring(tailStart);
    if ('`'.allMatches(tail).length.isOdd) {
      final idx = raw.lastIndexOf('`');
      if (idx < safeEnd) safeEnd = idx;
    }
    if ('*'.allMatches(tail).length.isOdd) {
      final idx = raw.lastIndexOf('*');
      if (idx < safeEnd) safeEnd = idx;
    }

    return safeEnd;
  }

  bool _endsWithProtectedAbbreviation(String fragment) {
    final trimmed = fragment.trimRight();
    return RegExp(
      r'(?:\b(?:e\.g|i\.e|etc|vs|approx|Mr|Mrs|Ms|Dr|Prof|Jr|Sr|No)|\d)\.$',
      caseSensitive: false,
    ).hasMatch(trimmed);
  }
}
