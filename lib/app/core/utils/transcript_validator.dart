import '../constants/stt_constants.dart';
import 'audio_vad_analyzer.dart';
import 'text_sanitizer.dart';

/// Structured outcome from Gate 2 transcript validation.
class TranscriptValidationResult {
  final bool isValid;
  final String cleanedText;
  final String? rejectionReason;

  const TranscriptValidationResult._({
    required this.isValid,
    required this.cleanedText,
    this.rejectionReason,
  });

  const TranscriptValidationResult.accepted(String text)
      : this._(isValid: true, cleanedText: text);

  const TranscriptValidationResult.rejected(String reason)
      : this._(isValid: false, cleanedText: '', rejectionReason: reason);
}

/// Gate 2 filter applied to every STT result (and typed message) before
/// rendering, persisting, or sending to the AI.
class TranscriptValidator {
  TranscriptValidator._();

  /// Validates [rawText] using content checks, Whisper reliability signals,
  /// repetition/script detection, and contextual hallucination gating.
  static TranscriptValidationResult validate(
    String rawText, {
    VadAudioMetrics? vadMetrics,
    bool isTypedInput = false,
    double? noSpeechProb,
    double? avgLogProb,
    bool expectLatinScript = true,
  }) {
    var working = rawText.trim();
    if (working.isEmpty) {
      return const TranscriptValidationResult.rejected('empty_text');
    }

    // Strip Whisper non-speech special tokens & bracketed sound/silence annotations
    working = working.replaceAll(RegExp(r'<\|[^|>]+\|>'), ' ');
    working = working.replaceAll(SttConstants.nonSpeechBracketTagRegex, ' ');

    final cleaned = TextSanitizer.sanitizeUserInput(working);
    if (cleaned.isEmpty) {
      return const TranscriptValidationResult.rejected('empty_after_sanitization');
    }

    // Require at least one Unicode letter or digit (rejects ".", "...", "-", symbols)
    if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(cleaned)) {
      return const TranscriptValidationResult.rejected('no_alphanumeric_content');
    }

    // Minimum length rule
    if (cleaned.length < SttConstants.minContentLength) {
      return const TranscriptValidationResult.rejected('below_min_length');
    }

    // Engine reliability thresholds when exposed by the STT backend
    if (noSpeechProb != null &&
        noSpeechProb > SttConstants.maxNoSpeechProbability) {
      return const TranscriptValidationResult.rejected('high_no_speech_probability');
    }
    if (avgLogProb != null && avgLogProb < SttConstants.minAvgLogProbability) {
      return const TranscriptValidationResult.rejected('low_avg_log_probability');
    }

    // Expect primarily Latin script when session language is English
    if (expectLatinScript) {
      final totalLetters = RegExp(r'\p{L}', unicode: true)
          .allMatches(cleaned)
          .length;
      if (totalLetters > 0) {
        final latinLetters = RegExp(r'[A-Za-z\u00C0-\u024F]')
            .allMatches(cleaned)
            .length;
        if ((latinLetters / totalLetters) < SttConstants.minLatinScriptRatio) {
          return const TranscriptValidationResult.rejected('non_latin_script');
        }
      }
    }

    // Normalize into lowercase word tokens for attribution, repetition & phrase checks
    final normalizedPhrase = cleaned
        .toLowerCase()
        .replaceAll(RegExp(r"[^\p{L}\p{N}\s]", unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (!isTypedInput) {
      for (final pattern in SttConstants.hallucinationAttributionPatterns) {
        if (normalizedPhrase.contains(pattern)) {
          return const TranscriptValidationResult.rejected(
            'hallucination_attribution',
          );
        }
      }
    }

    final words = normalizedPhrase
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();

    if (words.isEmpty) {
      return const TranscriptValidationResult.rejected('no_words');
    }

    if (_hasRepetitiveGarbage(words)) {
      return const TranscriptValidationResult.rejected('repetitive_garbage');
    }

    // Hallucination short-phrase gate applies ONLY when the entire STT output is
    // one of the isolated phantom phrases (so "I built X, thank you." stays accepted!).
    if (!isTypedInput &&
        SttConstants.weakAudioHallucinationPhrases.contains(normalizedPhrase)) {
      if (SttConstants.alwaysBlockedSoleSttTokens.contains(normalizedPhrase)) {
        return TranscriptValidationResult.rejected(
          'blocked_sole_hallucination:$normalizedPhrase',
        );
      }

      if (!_hasReliableClearSpeech(
        vadMetrics,
        noSpeechProb: noSpeechProb,
        avgLogProb: avgLogProb,
      )) {
        return TranscriptValidationResult.rejected(
          'weak_audio_hallucination:$normalizedPhrase',
        );
      }
    }

    return TranscriptValidationResult.accepted(cleaned);
  }

  static bool _hasRepetitiveGarbage(List<String> words) {
    // 1. Same single word repeated 4+ times consecutively ("you you you you")
    var streak = 1;
    for (var i = 1; i < words.length; i++) {
      if (words[i] == words[i - 1]) {
        streak++;
        if (streak >= 4) return true;
      } else {
        streak = 1;
      }
    }

    // 2. Repeated 2-word loop 3+ times consecutively ("thank you thank you thank you")
    if (words.length >= 6) {
      for (var i = 0; i <= words.length - 6; i++) {
        final w0 = words[i];
        final w1 = words[i + 1];
        if (words[i + 2] == w0 &&
            words[i + 3] == w1 &&
            words[i + 4] == w0 &&
            words[i + 5] == w1) {
          return true;
        }
      }
    }

    // 3. Extremely low lexical uniqueness on longer strings (e.g. >= 6 words, <35% unique)
    if (words.length >= 6) {
      final unique = words.toSet().length;
      if ((unique / words.length) < 0.35) {
        return true;
      }
    }

    return false;
  }

  static bool _hasReliableClearSpeech(
    VadAudioMetrics? vad, {
    double? noSpeechProb,
    double? avgLogProb,
  }) {
    if (noSpeechProb != null && noSpeechProb > 0.35) return false;
    if (avgLogProb != null && avgLogProb < -0.7) return false;
    if (vad == null || !vad.hasSpeech) return false;

    // Sustained voiced utterance (>= 1.0 s) at decent average speech RMS
    if (vad.speechDurationMs >= SttConstants.reliableShortPhraseDurationMs &&
        vad.averageSpeechRms >= SttConstants.reliableShortPhraseAvgRms) {
      return true;
    }

    // Or crisp, clearly audible close-mic phrase (>= 450 ms, high energy & high SNR)
    final snrFloor = vad.noiseFloorRms > 0.0005 ? vad.noiseFloorRms : 0.005;
    if (vad.speechDurationMs >= SttConstants.clearBurstMinDurationMs &&
        vad.averageSpeechRms >= SttConstants.clearBurstMinAvgRms &&
        vad.peakRms >= SttConstants.clearBurstMinPeakRms &&
        vad.averageSpeechRms >= snrFloor * SttConstants.clearBurstMinSnrRatio) {
      return true;
    }

    return false;
  }
}
