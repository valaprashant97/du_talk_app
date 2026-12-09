import 'dart:math' as math;
import 'dart:typed_data';
import '../constants/stt_constants.dart';

/// Sensitivity configuration for Gate 1 Voice Activity Detection (VAD).
class VadConfig {
  final int sampleRateHz;
  final int frameDurationMs;
  final int calibrationWindowMs;
  final int minSpeechDurationMs;
  final int trimPaddingMs;
  final double minAbsRms;
  final double additiveMargin;
  final double multiplier;
  final double maxNoiseFloorRms;

  const VadConfig({
    this.sampleRateHz = SttConstants.sampleRateHz,
    this.frameDurationMs = SttConstants.frameDurationMs,
    this.calibrationWindowMs = SttConstants.calibrationWindowMs,
    this.minSpeechDurationMs = SttConstants.minSpeechDurationMs,
    this.trimPaddingMs = SttConstants.trimPaddingMs,
    this.minAbsRms = SttConstants.lowSensitivityMinAbsRms,
    this.additiveMargin = SttConstants.lowSensitivityAdditiveMargin,
    this.multiplier = SttConstants.lowSensitivityMultiplier,
    this.maxNoiseFloorRms = 0.020,
  });

  /// Maps Settings "Voice Recognition" Low (tiny.en) / Medium (base.en) / High (small.en)
  /// to calibrated VAD sensitivity margins.
  factory VadConfig.forRecognitionQuality({
    VoiceRecognitionQuality? quality,
    bool highSensitivity = false,
  }) {
    final resolved = quality ??
        (highSensitivity
            ? VoiceRecognitionQuality.high
            : VoiceRecognitionQuality.low);
    switch (resolved) {
      case VoiceRecognitionQuality.low:
        return const VadConfig(
          minAbsRms: SttConstants.lowSensitivityMinAbsRms,
          additiveMargin: SttConstants.lowSensitivityAdditiveMargin,
          multiplier: SttConstants.lowSensitivityMultiplier,
        );
      case VoiceRecognitionQuality.medium:
        return const VadConfig(
          minAbsRms: SttConstants.mediumSensitivityMinAbsRms,
          additiveMargin: SttConstants.mediumSensitivityAdditiveMargin,
          multiplier: SttConstants.mediumSensitivityMultiplier,
        );
      case VoiceRecognitionQuality.high:
        return const VadConfig(
          minAbsRms: SttConstants.highSensitivityMinAbsRms,
          additiveMargin: SttConstants.highSensitivityAdditiveMargin,
          multiplier: SttConstants.highSensitivityMultiplier,
        );
    }
  }
}

/// Acoustic summary produced by Gate 1 VAD analysis and consumed by Gate 2.
class VadAudioMetrics {
  final bool hasSpeech;
  final int totalDurationMs;
  final int speechDurationMs;
  final double noiseFloorRms;
  final double thresholdRms;
  final double peakRms;
  final double averageRms;
  final double averageSpeechRms;
  final int firstSpeechSampleIndex;
  final int lastSpeechSampleIndex;
  final String? rejectionReason;

  const VadAudioMetrics({
    required this.hasSpeech,
    required this.totalDurationMs,
    required this.speechDurationMs,
    required this.noiseFloorRms,
    required this.thresholdRms,
    required this.peakRms,
    required this.averageRms,
    required this.averageSpeechRms,
    required this.firstSpeechSampleIndex,
    required this.lastSpeechSampleIndex,
    this.rejectionReason,
  });

  const VadAudioMetrics.empty([String reason = 'empty_audio'])
      : hasSpeech = false,
        totalDurationMs = 0,
        speechDurationMs = 0,
        noiseFloorRms = 0.0,
        thresholdRms = 0.0,
        peakRms = 0.0,
        averageRms = 0.0,
        averageSpeechRms = 0.0,
        firstSpeechSampleIndex = 0,
        lastSpeechSampleIndex = 0,
        rejectionReason = reason;
}

/// Complete Gate 1 output including trimmed audio samples and optional 16 kHz mono WAV.
class VadAnalysisResult {
  final VadAudioMetrics metrics;
  final Int16List? trimmedSamples;
  final Uint8List? trimmedWavBytes;

  const VadAnalysisResult({
    required this.metrics,
    this.trimmedSamples,
    this.trimmedWavBytes,
  });

  bool get hasSpeech => metrics.hasSpeech && trimmedSamples != null;
}

/// Gate 1 Voice Activity Detector & silence trimmer operating on 16-bit signed PCM.
class AudioVadAnalyzer {
  AudioVadAnalyzer._();

  /// Analyzes [samples] against calibrated ambient noise floor and energy thresholds.
  /// Returns `trimmedSamples` & `trimmedWavBytes` only when real speech is detected.
  static VadAnalysisResult analyzePcm16(
    Int16List samples, {
    VadConfig config = const VadConfig(),
  }) {
    if (samples.isEmpty) {
      return const VadAnalysisResult(metrics: VadAudioMetrics.empty('empty_audio'));
    }

    final frameSamples = math.max(
      1,
      (config.sampleRateHz * config.frameDurationMs) ~/ 1000,
    );
    final totalDurationMs =
        ((samples.length * 1000) / config.sampleRateHz).round();

    // Compute per-frame RMS across all frames (trailing tail kept if >= half a frame)
    final frameRms = <double>[];
    final frameStarts = <int>[];
    final frameEnds = <int>[];

    double totalSumSq = 0.0;
    for (var offset = 0; offset < samples.length; offset += frameSamples) {
      final end = math.min(offset + frameSamples, samples.length);
      final len = end - offset;
      if (offset > 0 && len < frameSamples ~/ 2) {
        // Fold tiny trailing remainder into total energy only
        for (var i = offset; i < end; i++) {
          final norm = samples[i] / 32768.0;
          totalSumSq += norm * norm;
        }
        break;
      }

      double sumSq = 0.0;
      for (var i = offset; i < end; i++) {
        final norm = samples[i] / 32768.0;
        sumSq += norm * norm;
      }
      totalSumSq += sumSq;
      frameRms.add(math.sqrt(sumSq / len));
      frameStarts.add(offset);
      frameEnds.add(end);
    }

    if (frameRms.isEmpty) {
      return const VadAnalysisResult(metrics: VadAudioMetrics.empty('clip_too_short'));
    }

    // Calibrate noise floor from the first ~400 ms (or available frames),
    // taking a lower percentile so initial breaths or immediate words do not
    // skew the threshold unreasonably high, capped at maxNoiseFloorRms.
    final calibrationFrames = math.max(
      1,
      math.min(
        frameRms.length,
        config.calibrationWindowMs ~/ config.frameDurationMs,
      ),
    );
    final calibSorted = frameRms.sublist(0, calibrationFrames)..sort();
    final percentileIdx = math.min(
      calibSorted.length - 1,
      ((calibSorted.length - 1) * 0.35).floor(),
    );
    final rawFloor = calibSorted[percentileIdx];
    final noiseFloorRms = math.min(rawFloor, config.maxNoiseFloorRms);

    final thresholdRms = math.max(
      config.minAbsRms,
      math.max(
        noiseFloorRms * config.multiplier,
        noiseFloorRms + config.additiveMargin,
      ),
    );

    double peakRms = 0.0;
    double speechRmsSum = 0.0;
    int voicedFrames = 0;
    int firstSpeechSample = -1;
    int lastSpeechSample = -1;

    for (var i = 0; i < frameRms.length; i++) {
      final rms = frameRms[i];
      if (rms > peakRms) peakRms = rms;
      if (rms >= thresholdRms) {
        voicedFrames++;
        speechRmsSum += rms;
        if (firstSpeechSample == -1) {
          firstSpeechSample = frameStarts[i];
        }
        lastSpeechSample = frameEnds[i];
      }
    }

    final speechDurationMs = voicedFrames * config.frameDurationMs;
    final averageRms = math.sqrt(totalSumSq / samples.length);
    final averageSpeechRms =
        voicedFrames > 0 ? (speechRmsSum / voicedFrames) : 0.0;

    if (peakRms < thresholdRms || voicedFrames == 0) {
      return VadAnalysisResult(
        metrics: VadAudioMetrics(
          hasSpeech: false,
          totalDurationMs: totalDurationMs,
          speechDurationMs: 0,
          noiseFloorRms: noiseFloorRms,
          thresholdRms: thresholdRms,
          peakRms: peakRms,
          averageRms: averageRms,
          averageSpeechRms: 0.0,
          firstSpeechSampleIndex: 0,
          lastSpeechSampleIndex: 0,
          rejectionReason: 'below_peak_threshold',
        ),
      );
    }

    if (speechDurationMs < config.minSpeechDurationMs) {
      return VadAnalysisResult(
        metrics: VadAudioMetrics(
          hasSpeech: false,
          totalDurationMs: totalDurationMs,
          speechDurationMs: speechDurationMs,
          noiseFloorRms: noiseFloorRms,
          thresholdRms: thresholdRms,
          peakRms: peakRms,
          averageRms: averageRms,
          averageSpeechRms: averageSpeechRms,
          firstSpeechSampleIndex: firstSpeechSample,
          lastSpeechSampleIndex: lastSpeechSample,
          rejectionReason: 'insufficient_speech_duration',
        ),
      );
    }

    // Trim leading & trailing silence while preserving short padding around speech
    final padSamples = (config.sampleRateHz * config.trimPaddingMs) ~/ 1000;
    final trimStart = math.max(0, firstSpeechSample - padSamples);
    final trimEnd = math.min(samples.length, lastSpeechSample + padSamples);
    final trimmed = Int16List.sublistView(samples, trimStart, trimEnd);
    final wavBytes = encodeWav16kMono(
      trimmed,
      sampleRateHz: config.sampleRateHz,
    );

    return VadAnalysisResult(
      metrics: VadAudioMetrics(
        hasSpeech: true,
        totalDurationMs: totalDurationMs,
        speechDurationMs: speechDurationMs,
        noiseFloorRms: noiseFloorRms,
        thresholdRms: thresholdRms,
        peakRms: peakRms,
        averageRms: averageRms,
        averageSpeechRms: averageSpeechRms,
        firstSpeechSampleIndex: firstSpeechSample,
        lastSpeechSampleIndex: lastSpeechSample,
      ),
      trimmedSamples: trimmed,
      trimmedWavBytes: wavBytes,
    );
  }

  /// Decodes raw little-endian 16-bit PCM byte buffer into [Int16List].
  static Int16List decodePcm16Bytes(Uint8List bytes) {
    final sampleCount = bytes.length ~/ 2;
    if (sampleCount == 0) return Int16List(0);
    final data = ByteData.sublistView(bytes);
    final out = Int16List(sampleCount);
    for (var i = 0; i < sampleCount; i++) {
      out[i] = data.getInt16(i * 2, Endian.little);
    }
    return out;
  }

  /// Extracts mono 16-bit PCM samples from a standard WAV byte buffer (converting stereo to mono if needed).
  static Int16List? extractPcm16FromWav(Uint8List wavBytes) {
    if (wavBytes.length < 44) return null;
    final bd = ByteData.sublistView(wavBytes);
    final riff = String.fromCharCodes(wavBytes.sublist(0, 4));
    final wave = String.fromCharCodes(wavBytes.sublist(8, 12));
    if (riff != 'RIFF' || wave != 'WAVE') return null;

    int channels = 1;
    int bitsPerSample = 16;
    var offset = 12;

    while (offset + 8 <= wavBytes.length) {
      final chunkId = String.fromCharCodes(wavBytes.sublist(offset, offset + 4));
      final chunkSize = bd.getUint32(offset + 4, Endian.little);
      final dataStart = offset + 8;

      if (chunkId == 'fmt ' && dataStart + 16 <= wavBytes.length) {
        channels = bd.getUint16(dataStart + 2, Endian.little);
        bitsPerSample = bd.getUint16(dataStart + 14, Endian.little);
      } else if (chunkId == 'data') {
        final safeEnd = math.min(wavBytes.length, dataStart + chunkSize);
        final rawData = Uint8List.sublistView(wavBytes, dataStart, safeEnd);
        if (bitsPerSample != 16) return null;
        final rawSamples = decodePcm16Bytes(rawData);
        if (channels == 1) return rawSamples;
        if (channels == 2) {
          final monoLen = rawSamples.length ~/ 2;
          final mono = Int16List(monoLen);
          for (var i = 0; i < monoLen; i++) {
            mono[i] = ((rawSamples[i * 2] + rawSamples[i * 2 + 1]) ~/ 2);
          }
          return mono;
        }
        return null;
      }

      final paddedSize = chunkSize + (chunkSize.isOdd ? 1 : 0);
      offset = dataStart + paddedSize;
    }

    return null;
  }

  /// Encodes 16-bit signed PCM mono samples into a valid RIFF/WAVE byte buffer.
  static Uint8List encodeWav16kMono(
    Int16List samples, {
    int sampleRateHz = SttConstants.sampleRateHz,
  }) {
    const channels = SttConstants.numChannels;
    const bitsPerSample = SttConstants.bitsPerSample;
    final byteRate = sampleRateHz * channels * (bitsPerSample ~/ 8);
    const blockAlign = channels * (bitsPerSample ~/ 8);
    final dataSize = samples.length * 2;
    final out = Uint8List(44 + dataSize);
    final bd = ByteData.sublistView(out);

    void writeAscii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        out[offset + i] = s.codeUnitAt(i);
      }
    }

    writeAscii(0, 'RIFF');
    bd.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little);
    bd.setUint16(22, channels, Endian.little);
    bd.setUint32(24, sampleRateHz, Endian.little);
    bd.setUint32(28, byteRate, Endian.little);
    bd.setUint16(32, blockAlign, Endian.little);
    bd.setUint16(34, bitsPerSample, Endian.little);
    writeAscii(36, 'data');
    bd.setUint32(40, dataSize, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      bd.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return out;
  }
}

/// Real-time PCM16 monitor used while the microphone is open to accumulate audio,
/// calibrate the ambient floor, track peak/average levels, and detect long silence.
class LiveVadRecorderBuffer {
  final VadConfig config;
  final BytesBuilder _byteBuffer = BytesBuilder(copy: false);
  final List<double> _calibrationRms = [];

  int _remainderByte = -1;
  int _frameSampleCount = 0;
  double _frameSumSq = 0.0;
  int _voicedFrames = 0;
  int _trailingSilenceMs = 0;
  double _noiseFloorRms = 0.0;
  double _peakRms = 0.0;

  LiveVadRecorderBuffer({this.config = const VadConfig()});

  int get totalBytes => _byteBuffer.length;
  int get voicedFrames => _voicedFrames;
  int get speechDurationMs => _voicedFrames * config.frameDurationMs;
  int get trailingSilenceMs => _trailingSilenceMs;
  bool get hasDetectedSpeech => _voicedFrames > 0;
  bool get hasSufficientSpeech => speechDurationMs >= config.minSpeechDurationMs;
  double get currentNoiseFloorRms => _noiseFloorRms;
  double get peakRms => _peakRms;

  /// Returns true in Auto Mode once the user has spoken for at least
  /// [VadConfig.minSpeechDurationMs] and then paused for [silenceMs].
  bool isEndOfSpeechDetected({
    int silenceMs = SttConstants.autoEndOfSpeechSilenceMs,
  }) =>
      hasSufficientSpeech && _trailingSilenceMs >= silenceMs;

  /// Appends incoming raw PCM16 little-endian bytes and updates frame metrics live.
  void addChunk(Uint8List chunk) {
    if (chunk.isEmpty) return;
    _byteBuffer.add(chunk);

    final samplesPerFrame = math.max(
      1,
      (config.sampleRateHz * config.frameDurationMs) ~/ 1000,
    );
    final calibrationFrames = math.max(
      1,
      config.calibrationWindowMs ~/ config.frameDurationMs,
    );

    var index = 0;
    if (_remainderByte != -1) {
      final low = _remainderByte;
      final high = chunk[0];
      _remainderByte = -1;
      index = 1;
      _accumulateSample(_bytesToInt16(low, high), samplesPerFrame, calibrationFrames);
    }

    for (; index + 1 < chunk.length; index += 2) {
      _accumulateSample(
        _bytesToInt16(chunk[index], chunk[index + 1]),
        samplesPerFrame,
        calibrationFrames,
      );
    }

    if (index < chunk.length) {
      _remainderByte = chunk[index];
    }
  }

  static int _bytesToInt16(int low, int high) {
    final unsigned = (high << 8) | low;
    return unsigned >= 0x8000 ? unsigned - 0x10000 : unsigned;
  }

  void _accumulateSample(
    int sample,
    int samplesPerFrame,
    int calibrationFrames,
  ) {
    final norm = sample / 32768.0;
    _frameSumSq += norm * norm;
    _frameSampleCount++;

    if (_frameSampleCount >= samplesPerFrame) {
      final rms = math.sqrt(_frameSumSq / _frameSampleCount);
      _frameSumSq = 0.0;
      _frameSampleCount = 0;

      if (rms > _peakRms) _peakRms = rms;

      if (_calibrationRms.length < calibrationFrames) {
        _calibrationRms.add(rms);
        final sorted = List<double>.from(_calibrationRms)..sort();
        final pIdx = math.min(sorted.length - 1, ((sorted.length - 1) * 0.35).floor());
        _noiseFloorRms = math.min(sorted[pIdx], config.maxNoiseFloorRms);
      }

      final threshold = math.max(
        config.minAbsRms,
        math.max(
          _noiseFloorRms * config.multiplier,
          _noiseFloorRms + config.additiveMargin,
        ),
      );
      if (rms >= threshold) {
        _voicedFrames++;
        _trailingSilenceMs = 0;
      } else if (_voicedFrames > 0) {
        _trailingSilenceMs += config.frameDurationMs;
      }
    }
  }

  /// Finalizes captured bytes and runs the full Gate 1 VAD & silence-trimming pass.
  VadAnalysisResult finalizeAndAnalyze() {
    final bytes = _byteBuffer.takeBytes();
    final samples = AudioVadAnalyzer.decodePcm16Bytes(bytes);
    return AudioVadAnalyzer.analyzePcm16(samples, config: config);
  }

  void clear() {
    _byteBuffer.clear();
    _calibrationRms.clear();
    _remainderByte = -1;
    _frameSampleCount = 0;
    _frameSumSq = 0.0;
    _voicedFrames = 0;
    _trailingSilenceMs = 0;
    _noiseFloorRms = 0.0;
    _peakRms = 0.0;
  }
}
