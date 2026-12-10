import 'text_sanitizer.dart';

/// Cleans and normalizes text right before sending it to the TTS engine.
///
/// Guarantees that no emoji, pictograph, markdown, URL, or raw symbol ever
/// reaches the speech synthesizer, while expanding common symbols and acronyms
/// into natural spoken English.
class TtsTextCleaner {
  TtsTextCleaner._();

  static final RegExp _nonTtsCharsRegex = RegExp(
    r"[^\p{L}\p{M}\p{N}\s.,?!':\-]",
    unicode: true,
  );

  /// Cleans [rawText] into natural spoken English safe for TTS playback.
  static String clean(String rawText) {
    if (rawText.trim().isEmpty) return '';

    var text = rawText;

    // 1. Keep markdown link anchor text, then remove all bare URLs
    text = text.replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), ' ');
    text = text.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^)]+\)'),
      (m) => m[1]!,
    );
    text = text.replaceAll(RegExp(r'https?:\/\/\S+', caseSensitive: false), ' ');
    text = text.replaceAll(RegExp(r'\bwww\.\S+', caseSensitive: false), ' ');

    // 2. Expand spoken symbols before general sanitization strips them
    text = text.replaceAllMapped(
      RegExp(r'(\d+)\s*\/\s*(\d+)'),
      (m) => '${m[1]} out of ${m[2]}',
    );
    text = text.replaceAllMapped(
      RegExp(r'\b([A-Za-z0-9]+)\s*\/\s*([A-Za-z0-9]+)\b'),
      (m) => '${m[1]} or ${m[2]}',
    );
    text = text.replaceAll(RegExp(r'\s+\/\s+'), ', ');
    text = text.replaceAll('/', ' or ');

    text = text.replaceAllMapped(
      RegExp(r'(\d+(?:\.\d+)?)\s*%'),
      (m) => '${m[1]} percent',
    );
    text = text.replaceAll('%', ' percent ');

    text = text.replaceAll('&', ' and ');
    text = text.replaceAll(RegExp(r'\bC\+\+', caseSensitive: false), 'C plus plus');
    text = text.replaceAllMapped(
      RegExp(r'([A-Za-z0-9])\s*\+\s*([A-Za-z0-9])'),
      (m) => '${m[1]} and ${m[2]}',
    );

    // 3. Run TextSanitizer (without truncating user-clicked full-bubble playback)
    text = TextSanitizer.sanitize(
      text,
      enforceSentenceLimit: false,
      stripOpener: true,
    );
    if (text.isEmpty) return '';

    // 4. DuTalk & technical pronunciation expansions
    text = text.replaceAll(
      RegExp(r'\bdu_talk_app\b', caseSensitive: false),
      'DuTalk app',
    );
    text = text.replaceAll(RegExp(r'\bDuTalk\b'), 'Du Talk');
    text = text.replaceAll(RegExp(r'\bBLoC\b', caseSensitive: false), 'Block');
    text = text.replaceAll(RegExp(r'\bGetX\b', caseSensitive: false), 'Get X');
    text = text.replaceAll(RegExp(r'\bUI\b'), 'U I');
    text = text.replaceAll(RegExp(r'\bUX\b'), 'U X');
    text = text.replaceAll(RegExp(r'\bAI\b'), 'A I');
    text = text.replaceAll(RegExp(r'\bAPI\b'), 'A P I');
    text = text.replaceAll(RegExp(r'\bAPIs\b'), 'A P Is');
    text = text.replaceAll(RegExp(r'\bTTS\b'), 'T T S');
    text = text.replaceAll(RegExp(r'\bSTT\b'), 'S T T');
    text = text.replaceAll(RegExp(r'\bCEFR\b'), 'C E F R');

    // 5. Conversational abbreviation and metric expansions
    text = text.replaceAll(
      RegExp(r'\be\.g\.,?\s*', caseSensitive: false),
      'for example, ',
    );
    text = text.replaceAll(
      RegExp(r'\bi\.e\.,?\s*', caseSensitive: false),
      'that is, ',
    );
    text = text.replaceAll(
      RegExp(r'\betc\.?\b', caseSensitive: false),
      'etcetera',
    );
    text = text.replaceAll(RegExp(r'\bvs\.?\b', caseSensitive: false), 'versus');
    text = text.replaceAll(
      RegExp(r'\bapprox\.?\b', caseSensitive: false),
      'approximately',
    );
    text = text.replaceAll(
      RegExp(r'\bwpm\b', caseSensitive: false),
      'words per minute',
    );
    text = text.replaceAll(RegExp(r'\bWPM\b'), 'words per minute');
    text = text.replaceAll(
      RegExp(r'\bmins?\.\b', caseSensitive: false),
      'minutes',
    );
    text = text.replaceAll(
      RegExp(r'\bsecs?\.\b', caseSensitive: false),
      'seconds',
    );
    text = text.replaceAll(
      RegExp(r'\bhrs?\.\b', caseSensitive: false),
      'hours',
    );

    text = text.replaceAllMapped(
      RegExp(r'\b[Nn]o\.\s*(\d+)\b'),
      (m) => 'Number ${m[1]}',
    );
    text = text.replaceAllMapped(
      RegExp(r'\b[Qq](\d+)\b'),
      (m) => 'Question ${m[1]}',
    );
    text = text.replaceAllMapped(
      RegExp(r'(\d+(?:\.\d+)?)\s*x\b', caseSensitive: false),
      (m) => '${m[1]} times',
    );

    // 6. Prosody normalization & final strict non-symbol pass
    text = text.replaceAll(RegExp(r'\s+-\s+'), ', ');
    text = text.replaceAll(RegExp(r'\.{3,}'), ', ');
    text = text.replaceAll(RegExp(r'!{2,}'), '!');
    text = text.replaceAll(RegExp(r'\?{2,}'), '?');
    text = text.replaceAll(RegExp(r'!\?|\?!'), '?');

    text = text.replaceAll(_nonTtsCharsRegex, ' ');
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    text = text.replaceAllMapped(RegExp(r'\s+([,.!?:])'), (m) => m[1]!);
    text = text.replaceAll(RegExp(r'[,;:\s]+$'), '').trim();

    if (text.isNotEmpty && !RegExp(r'[.!?]$').hasMatch(text)) {
      text = '$text.';
    }

    return text;
  }
}
