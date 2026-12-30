/// Microphone activation mode in the live interview/conversation session.
enum MicrophoneMode {
  manual('Manual Mode'),
  auto('Auto Mode');

  final String label;
  const MicrophoneMode(this.label);
}

/// Quality tier mapped from Settings -> Voice Recognition segmented control.
enum VoiceRecognitionQuality {
  low('Low'),
  medium('Medium'),
  high('High');

  final String label;
  const VoiceRecognitionQuality(this.label);
}

/// Centralized constants for Voice Activity Detection (VAD), audio capture timing,
/// and Whisper STT hallucination filtering.
class SttConstants {
  SttConstants._();

  // --- Audio Format ---
  static const int sampleRateHz = 16000;
  static const int numChannels = 1;
  static const int bitsPerSample = 16;

  // --- Gate 1: VAD Timing & Energy Defaults ---
  static const int frameDurationMs = 20;
  static const int samplesPerFrame = (sampleRateHz * frameDurationMs) ~/ 1000; // 320 samples

  /// Initial ambient noise-floor calibration window when mic opens (~400 ms).
  static const int calibrationWindowMs = 400;

  /// Minimum cumulative voiced audio required before invoking Whisper STT (~350 ms).
  static const int minSpeechDurationMs = 350;

  /// Leading and trailing silence padding preserved around detected speech.
  static const int trimPaddingMs = 180;

  /// Mic ON/OFF taps shorter than 300 ms are treated as accidental taps / silent cancels.
  static const int minTapDurationMs = 300;

  /// Settle delay after stopping TTS so speaker echo is not recorded into the mic.
  static const int postTtsResumeDelayMs = 300;

  /// Auto-stop quietly if the mic remains open with zero detected speech for 9 seconds.
  static const int silenceAutoStopMs = 9000;
  static const String silenceTimeoutHint =
      'I did not hear anything. Tap the mic and try again.';

  static const String microphoneDisabledMessage =
      'Microphone access is disabled. Press F4 or Fn + F4 to enable your microphone, then try again.';

  /// Trailing silence duration after real speech before Auto Mode stops and submits.
  static const int autoEndOfSpeechSilenceMs = 1500;

  /// Long-press duration on the microphone button to switch Manual/Auto modes.
  static const int modeSwitchHoldDurationMs = 2000;

  // Sensitivity presets mapped from Settings -> Voice Recognition (Low / Medium / High)
  // Low (tiny.en): stricter noise rejection margin
  static const double lowSensitivityMinAbsRms = 0.012;
  static const double lowSensitivityAdditiveMargin = 0.010;
  static const double lowSensitivityMultiplier = 2.5;

  // Medium (base.en): balanced noise rejection & speech pickup
  static const double mediumSensitivityMinAbsRms = 0.0105;
  static const double mediumSensitivityAdditiveMargin = 0.0085;
  static const double mediumSensitivityMultiplier = 2.3;

  // High (small.en): finer pickup while still rejecting ambient noise/zeros
  static const double highSensitivityMinAbsRms = 0.009;
  static const double highSensitivityAdditiveMargin = 0.007;
  static const double highSensitivityMultiplier = 2.1;

  static const double maxNoiseFloorRms = 0.06;

  // --- Gate 2: Confidence, Reliability & Hallucination Thresholds ---
  static const double maxNoSpeechProbability = 0.6;
  static const double minAvgLogProbability = -1.0;

  /// Thresholds separating phantom short phrases from clearly spoken answers.
  static const int reliableShortPhraseDurationMs = 1000;
  static const double reliableShortPhraseAvgRms = 0.018;
  static const int clearBurstMinDurationMs = 380;
  static const double clearBurstMinAvgRms = 0.035;
  static const double clearBurstMinPeakRms = 0.06;
  static const double clearBurstMinSnrRatio = 3.5;

  /// Minimum English Latin-letter ratio when session expects English script.
  static const double minLatinScriptRatio = 0.70;
  static const int minContentLength = 2;

  /// Exact normalized (lowercase, punctuation-stripped) phantom phrases commonly
  /// hallucinated by Whisper on silence or background noise.
  /// Phrases in this set are rejected when audio evidence is silent, short, or weak,
  /// whereas a real "Thank you" at the end of a full spoken answer passes cleanly.
  static const Set<String> weakAudioHallucinationPhrases = {
    'thank you',
    'thank you very much',
    'thank you so much',
    'thanks',
    'thanks a lot',
    'many thanks',
    'thanks for watching',
    'thank you for watching',
    'thanks for listening',
    'thank you for listening',
    'please subscribe',
    'subscribe',
    'like and subscribe',
    'see you next time',
    'see you',
    'you',
    'bye',
    'bye bye',
    'goodbye',
    'okay',
    'ok',
    'so',
    'uh',
    'um',
    'hmm',
    'hm',
    'mm',
    'mm hmm',
    'mmhmm',
    'mhm',
    'the end',
    'amara org',
    'applause',
    'music',
    'silence',
    'blank audio',
    'inaudible',
    'no speech',
    'noise',
    'laughter',
  };

  /// Single non-meaningful filler/artifact tokens rejected even at moderate loudness
  /// when they make up the entire STT output by themselves.
  static const Set<String> alwaysBlockedSoleSttTokens = {
    'you',
    'uh',
    'um',
    'hmm',
    'hm',
    'mm',
    'mm hmm',
    'mmhmm',
    'mhm',
    'the end',
    'thanks for watching',
    'thank you for watching',
    'thanks for listening',
    'thank you for listening',
    'please subscribe',
    'like and subscribe',
    'amara org',
    'blank audio',
    'silence',
    'inaudible',
    'no speech',
    'music',
    'applause',
    'laughter',
    'noise',
  };

  /// Subtitle / broadcast attribution artifacts rejected anywhere in STT output.
  static const List<String> hallucinationAttributionPatterns = [
    'subtitles by',
    'captioned by',
    'transcribed by',
    'amara.org',
    'amara org',
    'www.amara.org',
  ];

  /// Non-speech bracketed or parenthesized tags emitted by Whisper or sound models.
  static final RegExp nonSpeechBracketTagRegex = RegExp(
    r'[\[\(]\s*(?:'
    r'blank[_\s]?audio|inaudible|silence|music|noise|applause|laughter|'
    r'clicking|pause|no[_\s]?speech|unintelligible|coughing|breathing|'
    r'sigh|cheering|singing|footsteps|static|wind'
    r')[^\]\)]*[\]\)]',
    caseSensitive: false,
  );
}
