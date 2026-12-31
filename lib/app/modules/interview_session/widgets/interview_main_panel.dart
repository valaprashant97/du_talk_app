import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/stt_constants.dart';
import '../../../core/utils/karaoke_word_mapper.dart';
import '../../../services/tts_service.dart';

class InterviewMainPanel extends StatefulWidget {
  final String questionText;
  final String? questionUtteranceId;
  final bool isLoadingQuestion;
  final String? questionErrorMessage;
  final VoidCallback? onRetryQuestion;
  final int questionNumber;
  final int totalQuestions;
  final String interviewerRole;
  final String? selectedModulesText;
  final String? elapsedTimeText;
  final bool isListening;
  final bool isTranscribing;
  final bool isGenerating;
  final bool isConversationMode;
  final MicrophoneMode microphoneMode;
  final String? modeSwitchFeedback;
  final VoidCallback? onMicrophoneModeSwitch;
  final bool isModeHoldActive;
  final String? sttModelLabel;
  final bool isModelReady;
  final bool isLoadingModel;
  final bool isDownloadingModel;
  final double downloadProgress;
  final ValueChanged<bool>? onMicToggle;

  const InterviewMainPanel({
    super.key,
    this.questionText = '',
    this.questionUtteranceId,
    this.isLoadingQuestion = false,
    this.questionErrorMessage,
    this.onRetryQuestion,
    this.questionNumber = 3,
    this.totalQuestions = 8,
    this.interviewerRole = 'Mock Interview',
    this.selectedModulesText,
    this.elapsedTimeText,
    this.isListening = false,
    this.isTranscribing = false,
    this.isGenerating = false,
    this.isConversationMode = false,
    this.microphoneMode = MicrophoneMode.manual,
    this.modeSwitchFeedback,
    this.onMicrophoneModeSwitch,
    this.isModeHoldActive = false,
    this.sttModelLabel,
    this.isModelReady = true,
    this.isLoadingModel = false,
    this.isDownloadingModel = false,
    this.downloadProgress = 0.0,
    this.onMicToggle,
  });

  @override
  State<InterviewMainPanel> createState() => _InterviewMainPanelState();
}

class _InterviewMainPanelState extends State<InterviewMainPanel>
    with TickerProviderStateMixin {
  bool _isMicHovered = false;

  late AnimationController _pulseController;
  late AnimationController _waveController;
  late AnimationController _holdController;
  final ScrollController _questionScrollController = ScrollController();
  Timer? _modeHoldTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    // Flutter's long-press recognizer triggers at ~500 ms; animate & time the
    // remaining 1500 ms so a full 2000 ms hold switches microphone mode.
    _holdController = AnimationController(
      vsync: this,
      duration: const Duration(
        milliseconds: SttConstants.modeSwitchHoldDurationMs - 500,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant InterviewMainPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isModeHoldActive && widget.isModeHoldActive) {
      _holdController.forward(from: 0.0);
    } else if (oldWidget.isModeHoldActive && !widget.isModeHoldActive) {
      _holdController.stop();
      _holdController.reset();
    }
  }

  @override
  void dispose() {
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    _modeHoldTimer?.cancel();
    _pulseController.dispose();
    _waveController.dispose();
    _holdController.dispose();
    _questionScrollController.dispose();
    super.dispose();
  }

  void _startModeHold() {
    if (widget.onMicrophoneModeSwitch == null || widget.isTranscribing) return;
    _modeHoldTimer?.cancel();
    _holdController.forward(from: 0.0);
    _modeHoldTimer = Timer(
      const Duration(milliseconds: SttConstants.modeSwitchHoldDurationMs - 500),
      () {
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        _holdController.reset();
        widget.onMicrophoneModeSwitch?.call();
      },
    );
  }

  void _cancelModeHold() {
    _modeHoldTimer?.cancel();
    _modeHoldTimer = null;
    if (_holdController.isAnimating || _holdController.value > 0) {
      _holdController.stop();
      _holdController.reset();
    }
  }

  bool get _isListening => widget.isListening;

  void _toggleMic() {
    if (widget.isTranscribing || (widget.isGenerating && !_isListening)) return;
    if (!_isListening && Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    widget.onMicToggle?.call(!_isListening);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final primaryTextColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondaryTextColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final mutedTextColor = isDark
        ? AppColors.darkTextMuted
        : AppColors.lightTextMuted;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
          ),
          child: SizedBox(
            width: double.infinity,
            height: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildAiAvatarSection(
                  isDark,
                  primaryTextColor,
                  secondaryTextColor,
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Align(
                    alignment: Alignment.center,
                    child: _buildQuestionCard(
                      isDark,
                      borderColor,
                      primaryTextColor,
                      secondaryTextColor,
                      expandVertically: true,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildListeningStateVisualizer(
                      isDark,
                      primaryTextColor,
                      secondaryTextColor,
                    ),
                    const SizedBox(height: 12),
                    _buildMicrophoneButton(isDark),
                    const SizedBox(height: 14),
                    _buildInstructions(
                      isDark,
                      secondaryTextColor,
                      mutedTextColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAiAvatarSection(
    bool isDark,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = 1.0 + (_pulseController.value * 0.08);
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          (isDark ? AppColors.primaryLight : AppColors.primary)
                              .withValues(
                                alpha: 0.08 + (_pulseController.value * 0.06),
                              ),
                    ),
                  ),
                );
              },
            ),
            Container(
              width: 86,
              height: 86,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  'AI',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
        AppSpacing.h12,
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkActiveItemBg : AppColors.lightCard,
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Text(
            widget.interviewerRole,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: secondaryTextColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionCard(
    bool isDark,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor, {
    bool expandVertically = false,
  }) {
    final bool showShimmer = widget.isLoadingQuestion ||
        (widget.questionText.trim().isEmpty &&
            (widget.questionErrorMessage == null ||
                widget.questionErrorMessage!.isEmpty));

    final cardContent = AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: showShimmer
          ? _QuestionCardShimmer(
              key: const ValueKey('question_shimmer_placeholder'),
              isDark: isDark,
            )
          : (widget.questionErrorMessage != null &&
                  widget.questionErrorMessage!.isNotEmpty)
              ? _buildErrorContent(
                  isDark,
                  primaryTextColor,
                  secondaryTextColor,
                )
              : _buildKaraokeQuestionText(isDark, primaryTextColor),
    );

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(
        maxWidth: 780,
        minHeight: 110,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: borderColor.withValues(alpha: isDark ? 0.85 : 1.0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: expandVertically
          ? LayoutBuilder(
              builder: (context, innerConstraints) {
                return Scrollbar(
                  controller: _questionScrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _questionScrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 22,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.max(
                          0.0,
                          innerConstraints.maxHeight - 44,
                        ),
                      ),
                      child: Center(child: cardContent),
                    ),
                  ),
                );
              },
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
              child: Center(child: cardContent),
            ),
    );
  }

  Widget _buildKaraokeQuestionText(bool isDark, Color primaryTextColor) {
    final text = widget.questionText;
    final baseStyle = TextStyle(
      fontSize: 16.5,
      fontWeight: FontWeight.w600,
      height: 1.5,
      letterSpacing: -0.2,
      color: primaryTextColor,
    );

    if (!Get.isRegistered<TtsService>()) {
      return Text(
        text,
        key: const ValueKey<String>('question_text_content'),
        textAlign: TextAlign.center,
        style: baseStyle,
      );
    }

    final tts = TtsService.to;
    final mapper = KaraokeWordMapper(text);
    final spokenGreen = AppColors.successFor(isDark);
    final activeHighlightBg = spokenGreen.withValues(alpha: isDark ? 0.28 : 0.16);

    return Obx(() {
      final activeText = tts.activeSpokenDisplayText.value;
      final activeUtteranceId = tts.activeProgressUtteranceId.value;
      final matchesUtterance = widget.questionUtteranceId != null &&
              activeUtteranceId != null
          ? activeUtteranceId == widget.questionUtteranceId
          : activeText == text.trim();

      final int wordIdx = matchesUtterance ? tts.currentWordIndex.value : -1;
      final bool isSpeakingThis = matchesUtterance && tts.isPlaying.value;
      final bool isCompletedThis =
          matchesUtterance && tts.isUtteranceCompleted.value;

      int lastSeenWordIndex = -1;
      final spans = <InlineSpan>[];

      for (final segment in mapper.segments) {
        if (segment.wordIndex != null) {
          final idx = segment.wordIndex!;
          lastSeenWordIndex = idx;

          final bool isPreviouslySpoken =
              idx < wordIdx || (isCompletedThis && idx <= wordIdx);
          final bool isCurrentWord =
              isSpeakingThis && !isCompletedThis && idx == wordIdx;

          if (isCurrentWord) {
            spans.add(
              TextSpan(
                text: segment.text,
                style: baseStyle.copyWith(
                  color: isDark ? Colors.white : spokenGreen,
                  backgroundColor: activeHighlightBg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          } else if (isPreviouslySpoken) {
            spans.add(
              TextSpan(
                text: segment.text,
                style: baseStyle.copyWith(color: spokenGreen),
              ),
            );
          } else {
            spans.add(TextSpan(text: segment.text, style: baseStyle));
          }
        } else {
          final isAttachedPunctuation = segment.text.trim().isNotEmpty &&
              !segment.text.startsWith(RegExp(r'\s')) &&
              lastSeenWordIndex >= 0 &&
              (lastSeenWordIndex < wordIdx || isCompletedThis);

          spans.add(
            TextSpan(
              text: segment.text,
              style: isAttachedPunctuation
                  ? baseStyle.copyWith(color: spokenGreen)
                  : baseStyle,
            ),
          );
        }
      }

      return Text.rich(
        TextSpan(children: spans, style: baseStyle),
        key: const ValueKey<String>('question_text_content'),
        textAlign: TextAlign.center,
      );
    });
  }

  Widget _buildErrorContent(
    bool isDark,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    return Column(
      key: const ValueKey('question_error_state'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: AppColors.error,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                widget.questionErrorMessage ?? 'Failed to generate question.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.error,
                ),
              ),
            ),
          ],
        ),
        if (widget.onRetryQuestion != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.onRetryQuestion,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text(
              'Retry Question',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor:
                  isDark ? AppColors.darkTextPrimary : AppColors.primary,
              side: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAnimatedDotStatusPill(String label, Color accentColor) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.0,
                    fontWeight: FontWeight.w600,
                    color: accentColor,
                  ),
                ),
                _BouncingDots(color: accentColor),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListeningStateVisualizer(
    bool isDark,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    final accentColor = isDark ? AppColors.primaryLight : AppColors.primary;
    if (widget.isTranscribing) {
      return _buildAnimatedDotStatusPill('Transcribing', accentColor);
    }
    if (widget.isGenerating && !_isListening) {
      return _buildAnimatedDotStatusPill('Thinking', accentColor);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: _isListening
            ? AppColors.error.withValues(alpha: 0.09)
            : (isDark
                  ? AppColors.darkCard.withValues(alpha: 0.75)
                  : AppColors.lightCard),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(
          color: _isListening
              ? AppColors.error.withValues(alpha: 0.35)
              : (isDark
                    ? AppColors.darkBorder.withValues(alpha: 0.8)
                    : AppColors.lightBorder),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isListening) ...[
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                return Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(
                      alpha: 0.55 + (_pulseController.value * 0.45),
                    ),
                    shape: BoxShape.circle,
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
            const Text(
              'Listening',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
            const SizedBox(width: 10),
            _buildSoundWaveEqualizer(isDark),
          ] else if (widget.isDownloadingModel) ...[
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: widget.downloadProgress > 0
                    ? widget.downloadProgress
                    : null,
                color: isDark ? AppColors.primaryLight : AppColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'Downloading... ${(widget.downloadProgress * 100).toInt()}%',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                ),
              ),
            ),
          ] else if (widget.isLoadingModel) ...[
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: secondaryTextColor,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'Loading...',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: secondaryTextColor,
                ),
              ),
            ),
          ] else ...[
            Icon(
              widget.isModelReady
                  ? Icons.mic_none_rounded
                  : Icons.download_for_offline_outlined,
              size: 16,
              color: widget.isModelReady
                  ? secondaryTextColor
                  : AppColors.warning,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                widget.isModelReady
                    ? (widget.microphoneMode == MicrophoneMode.auto
                          ? 'Auto Mode — Speak when ready'
                          : 'Microphone ready — Tap to speak')
                    : 'Voice recognition not ready — Tap mic',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: secondaryTextColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSoundWaveEqualizer(bool isDark) {
    return AnimatedBuilder(
      animation: _waveController,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (index) {
            final wavePhase =
                (_waveController.value * 2 * math.pi) + (index * 0.9);
            final height = 4.0 + (math.sin(wavePhase).abs() * 12.0);

            return Container(
              width: 3,
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: AppColors.error,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildMicrophoneButton(bool isDark) {
    final isBusy = widget.isTranscribing || (widget.isGenerating && !_isListening);
    final isAutoMode = widget.microphoneMode == MicrophoneMode.auto;
    final accentColor = isDark ? AppColors.primaryLight : AppColors.primary;
    final secondaryTextColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MouseRegion(
          cursor: isBusy ? SystemMouseCursors.basic : SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isMicHovered = true),
          onExit: (_) => setState(() => _isMicHovered = false),
          child: GestureDetector(
            onTap: isBusy ? null : _toggleMic,
            onLongPressStart: widget.onMicrophoneModeSwitch == null
                ? null
                : (_) => _startModeHold(),
            onLongPressEnd: (_) => _cancelModeHold(),
            onLongPressCancel: _cancelModeHold,
            child: SizedBox(
              width: 82,
              height: 82,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_isListening)
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, _) {
                        final scale = 1.0 + (_pulseController.value * 0.16);
                        return Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.error.withValues(
                                alpha: 0.18 - (_pulseController.value * 0.12),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isBusy
                          ? (isDark
                                ? AppColors.darkActiveItemBg
                                : AppColors.lightCard)
                          : (_isListening
                                ? AppColors.error
                                : (isDark
                                      ? (_isMicHovered
                                            ? AppColors.darkActiveItemBg
                                            : AppColors.darkCard)
                                      : (_isMicHovered
                                            ? AppColors.lightBorder
                                            : AppColors.lightActiveItemBg))),
                      border: Border.all(
                        color: isBusy
                            ? (isDark
                                  ? AppColors.darkBorderSelected
                                  : AppColors.lightBorder)
                            : (_isListening
                                  ? AppColors.error.withValues(alpha: 0.65)
                                  : (_isMicHovered
                                        ? (isDark
                                              ? accentColor.withValues(alpha: 0.6)
                                              : AppColors.lightBorderSelected.withValues(alpha: 0.6))
                                        : (isDark
                                              ? AppColors.darkBorder
                                              : AppColors.lightBorderSelected.withValues(alpha: 0.35)))),
                        width: 1.5,
                      ),
                      boxShadow: _isListening
                          ? [
                              BoxShadow(
                                color: AppColors.error.withValues(alpha: 0.35),
                                blurRadius: 18,
                                spreadRadius: 2,
                              ),
                            ]
                          : [
                              BoxShadow(
                                color: isDark
                                    ? Colors.black.withValues(alpha: 0.4)
                                    : Colors.black.withValues(
                                        alpha: _isMicHovered ? 0.1 : 0.05,
                                      ),
                                blurRadius: _isMicHovered ? 12 : 6,
                                offset: const Offset(0, 3),
                              ),
                            ],
                    ),
                    child: Center(
                      child: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 30,
                        color: _isListening
                            ? Colors.white
                            : (isBusy
                                ? (isDark
                                      ? Colors.white.withValues(alpha: 0.55)
                                      : AppColors.lightTextMuted)
                                : (isDark
                                      ? Colors.white
                                      : AppColors.lightTextPrimary)),
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _holdController,
                    builder: (context, child) {
                      if (!_holdController.isAnimating &&
                          _holdController.value <= 0) {
                        return const SizedBox.shrink();
                      }
                      return SizedBox(
                        width: 76,
                        height: 76,
                        child: CircularProgressIndicator(
                          value: _holdController.value,
                          strokeWidth: 3.5,
                          strokeCap: StrokeCap.round,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            isDark
                                ? AppColors.primaryLight
                                : AppColors.primary,
                          ),
                          backgroundColor: isDark
                              ? AppColors.darkBorder.withValues(alpha: 0.7)
                              : AppColors.lightBorder,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        InkWell(
          key: ValueKey<String>('mode_badge_${widget.microphoneMode.name}'),
          onTap: isBusy ? null : widget.onMicrophoneModeSwitch,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: isAutoMode
                  ? accentColor.withValues(alpha: 0.10)
                  : (isDark ? AppColors.darkCard : AppColors.lightCard),
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              border: Border.all(
                color: isAutoMode
                    ? accentColor.withValues(alpha: 0.35)
                    : (isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isAutoMode
                      ? Icons.auto_awesome_rounded
                      : Icons.touch_app_rounded,
                  size: 12,
                  color: isAutoMode ? accentColor : secondaryTextColor,
                ),
                const SizedBox(width: 5),
                Text(
                  widget.microphoneMode.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isAutoMode ? accentColor : secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInstructions(
    bool isDark,
    Color secondaryTextColor,
    Color mutedTextColor,
  ) {
    return Text(
      'Tip : Hold mic or Space 2s to switch mode • Space to toggle • Esc to end',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: mutedTextColor.withValues(alpha: 0.85),
      ),
    );
  }
}

class _BouncingDots extends StatefulWidget {
  final Color color;

  const _BouncingDots({required this.color});

  @override
  State<_BouncingDots> createState() => _BouncingDotsState();
}

class _BouncingDotsState extends State<_BouncingDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(3, (index) {
            final phase = (_controller.value * 2 * math.pi) - (index * 0.6);
            final bounce = math.sin(phase);
            final offsetY = bounce > 0 ? -bounce * 2.5 : 0.0;

            return Container(
              margin: EdgeInsets.only(
                left: index == 0 ? 3.0 : 2.0,
                right: 1.5,
                bottom: 1.0,
              ),
              child: Transform.translate(
                offset: Offset(0, offsetY),
                child: Container(
                  width: 3.0,
                  height: 3.0,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _QuestionCardShimmer extends StatefulWidget {
  final bool isDark;
  const _QuestionCardShimmer({super.key, required this.isDark});

  @override
  State<_QuestionCardShimmer> createState() => _QuestionCardShimmerState();
}

class _QuestionCardShimmerState extends State<_QuestionCardShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.isDark
        ? AppColors.shimmerBaseDark
        : AppColors.lightBorder;
    final highlightColor = widget.isDark
        ? AppColors.shimmerHighlightDark
        : AppColors.lightBackground;

    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: const Alignment(-1.0, -0.3),
              end: const Alignment(1.0, 0.3),
              stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
              colors: [
                baseColor,
                baseColor,
                highlightColor,
                baseColor,
                baseColor,
              ],
              transform: _SlidingGradientTransform(
                slidePercent: _shimmerController.value,
              ),
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 140,
            height: 12,
            decoration: BoxDecoration(
              color: baseColor,
              borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
            ),
          ),
          const SizedBox(height: 16),
          FractionallySizedBox(
            widthFactor: 0.82,
            child: Container(
              height: 14,
              decoration: BoxDecoration(
                color: baseColor,
                borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
              ),
            ),
          ),
          const SizedBox(height: 10),
          FractionallySizedBox(
            widthFactor: 0.94,
            child: Container(
              height: 14,
              decoration: BoxDecoration(
                color: baseColor,
                borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
              ),
            ),
          ),
          const SizedBox(height: 10),
          FractionallySizedBox(
            widthFactor: 0.52,
            child: Container(
              height: 14,
              decoration: BoxDecoration(
                color: baseColor,
                borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlidingGradientTransform extends GradientTransform {
  final double slidePercent;
  const _SlidingGradientTransform({required this.slidePercent});

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(
      (slidePercent * 2.5 - 1.25) * bounds.width,
      0.0,
      0.0,
    );
  }
}
