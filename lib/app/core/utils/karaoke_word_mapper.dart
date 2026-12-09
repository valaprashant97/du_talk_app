import 'dart:math' as math;

/// A contiguous slice of display text representing either a spoken word or
/// non-word formatting (spaces, punctuation, newlines).
class KaraokeTextSegment {
  final String text;
  final int? wordIndex;
  final int startOffset;
  final int endOffset;

  const KaraokeTextSegment({
    required this.text,
    required this.wordIndex,
    required this.startOffset,
    required this.endOffset,
  });

  bool get isWord => wordIndex != null;
}

/// Tokenizes display text while preserving all punctuation, spaces, and
/// formatting, and maps real-time TTS word-boundary callbacks to display word
/// indices.
class KaraokeWordMapper {
  static final RegExp _wordRegex = RegExp(
    r"[\p{L}\p{N}]+(?:['’\-][\p{L}\p{N}]+)*",
    unicode: true,
  );
  static final RegExp _nonAlphaNumRegex = RegExp(
    r"[^\p{L}\p{N}]",
    unicode: true,
  );

  final String displayText;
  late final List<KaraokeTextSegment> segments;
  late final List<String> _normalizedWords;

  KaraokeWordMapper(this.displayText) {
    final parsedSegments = <KaraokeTextSegment>[];
    final normWords = <String>[];

    int cursor = 0;
    int wordIdx = 0;

    for (final match in _wordRegex.allMatches(displayText)) {
      if (match.start > cursor) {
        parsedSegments.add(
          KaraokeTextSegment(
            text: displayText.substring(cursor, match.start),
            wordIndex: null,
            startOffset: cursor,
            endOffset: match.start,
          ),
        );
      }

      final wordText = displayText.substring(match.start, match.end);
      parsedSegments.add(
        KaraokeTextSegment(
          text: wordText,
          wordIndex: wordIdx,
          startOffset: match.start,
          endOffset: match.end,
        ),
      );
      normWords.add(_normalize(wordText));
      wordIdx++;
      cursor = match.end;
    }

    if (cursor < displayText.length) {
      parsedSegments.add(
        KaraokeTextSegment(
          text: displayText.substring(cursor),
          wordIndex: null,
          startOffset: cursor,
          endOffset: displayText.length,
        ),
      );
    }

    segments = List<KaraokeTextSegment>.unmodifiable(parsedSegments);
    _normalizedWords = List<String>.unmodifiable(normWords);
  }

  int get wordCount => _normalizedWords.length;

  static String _normalize(String input) {
    return input.toLowerCase().replaceAll(_nonAlphaNumRegex, '');
  }

  /// Resolves the next display word index from a TTS progress callback.
  ///
  /// Never moves backwards within the same utterance.
  int resolveNextWordIndex({
    required int currentWordIndex,
    required String speechText,
    required int start,
    required int end,
    required String word,
  }) {
    if (_normalizedWords.isEmpty) return -1;

    String rawToken = word.trim();
    if (rawToken.isEmpty &&
        start >= 0 &&
        end > start &&
        end <= speechText.length) {
      rawToken = speechText.substring(start, end).trim();
    }

    final normSpoken = _normalize(rawToken);
    if (normSpoken.isEmpty) return currentWordIndex;

    // Handle multi-part expansions of the currently active word
    // (e.g., "DuTalk" -> "Du" + "Talk", "AI" -> "A" + "I").
    if (currentWordIndex >= 0 && currentWordIndex < _normalizedWords.length) {
      final currentNorm = _normalizedWords[currentWordIndex];
      if (currentNorm.length > normSpoken.length &&
          currentNorm.endsWith(normSpoken)) {
        return currentWordIndex;
      }
    }

    final int searchStart = math.max(0, currentWordIndex + 1);
    if (searchStart >= _normalizedWords.length) {
      return currentWordIndex;
    }

    final int searchEnd = math.min(_normalizedWords.length - 1, searchStart + 5);

    // 1. Exact normalized word match in lookahead window
    for (int i = searchStart; i <= searchEnd; i++) {
      if (_normalizedWords[i] == normSpoken) {
        return i;
      }
    }

    // 2. Prefix match for expanded acronyms/camelCase (e.g., "Du" -> "DuTalk")
    for (int i = searchStart; i <= searchEnd; i++) {
      if (_normalizedWords[i].startsWith(normSpoken)) {
        return i;
      }
    }

    return currentWordIndex;
  }
}
