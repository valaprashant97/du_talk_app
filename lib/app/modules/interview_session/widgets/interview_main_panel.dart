import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final minHeight = constraints.hasBoundedHeight
                ? math.max(500.0, constraints.maxHeight - (AppSpacing.xl * 2))
                : 500.0;
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxl,
                vertical: AppSpacing.xl,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildAiAvatarSection(
                        isDark,
                        primaryTextColor,
                        secondaryTextColor,
                      ),
                      _LoopingMarqueeSubtitle(
                        text:
                            widget.selectedModulesText ??
                            'Mock Interview • Software Engineer • Technical • Intermediate • Flutter, Dart',
                        isDark: isDark,
                      ),
                      _buildQuestionCard(
                        isDark,
                        borderColor,
                        primaryTextColor,
                        secondaryTextColor,
                      ),
                      _buildListeningStateVisualizer(
                        isDark,
                        primaryTextColor,
                        secondaryTextColor,
                      ),
                      _buildMicrophoneButton(isDark),
                      _buildInstructions(
                        isDark,
                        secondaryTextColor,
                        mutedTextColor,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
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
    Color secondaryTextColor,
  ) {
    final bool showShimmer = widget.isLoadingQuestion ||
        (widget.questionText.trim().isEmpty &&
            (widget.questionErrorMessage == null ||
                widget.questionErrorMessage!.isEmpty));

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 680),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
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
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(color: accentColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: accentColor,
            ),
          ),
          _BouncingDots(color: accentColor),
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
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: _isListening
            ? AppColors.error.withValues(alpha: 0.08)
            : (isDark ? AppColors.darkCard : AppColors.lightCard),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(
          color: _isListening
              ? AppColors.error.withValues(alpha: 0.3)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isListening) ...[
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Listening...',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.error,
              ),
            ),
            const SizedBox(width: 14),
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
          children: List.generate(7, (index) {
            final wavePhase =
                (_waveController.value * 2 * math.pi) + (index * 0.8);
            final height = 6.0 + (math.sin(wavePhase).abs() * 16.0);

            return Container(
              width: 3.5,
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 2),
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
              width: 76,
              height: 76,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isBusy
                          ? (isDark ? AppColors.darkActiveItemBg : AppColors.primary)
                          : (_isListening
                                ? AppColors.error
                                : (isDark
                                      ? (_isMicHovered
                                            ? AppColors.darkActiveItemBg
                                            : AppColors.darkCard)
                                      : (_isMicHovered
                                            ? AppColors.primaryDark
                                            : AppColors.primary))),
                      border: Border.all(
                        color: isBusy
                            ? (isDark
                                  ? AppColors.darkBorderSelected
                                  : AppColors.lightBorderSelected)
                            : (_isListening
                                  ? AppColors.error.withValues(alpha: 0.6)
                                  : (isDark
                                        ? AppColors.darkBorder
                                        : AppColors.lightBorder)),
                        width: 2.0,
                      ),
                      boxShadow: _isListening
                          ? [
                              BoxShadow(
                                color: AppColors.error.withValues(alpha: 0.45),
                                blurRadius: 24,
                                spreadRadius: 4,
                              ),
                            ]
                          : [
                              BoxShadow(
                                color: isDark
                                    ? Colors.black.withValues(alpha: 0.5)
                                    : AppColors.primary.withValues(
                                        alpha: _isMicHovered ? 0.35 : 0.2,
                                      ),
                                blurRadius: _isMicHovered ? 18 : 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                    ),
                    child: Center(
                      child: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 34,
                        color: isBusy
                            ? Colors.white.withValues(alpha: 0.55)
                            : Colors.white,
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
                      return Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: CircularProgressIndicator(
                            value: _holdController.value,
                            strokeWidth: 3.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white.withValues(alpha: 0.92),
                            ),
                            backgroundColor: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        AppSpacing.h8,
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: widget.modeSwitchFeedback != null
              ? Container(
                  key: ValueKey<String>('mode_toast_${widget.modeSwitchFeedback}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isAutoMode
                            ? Icons.auto_awesome_rounded
                            : Icons.touch_app_rounded,
                        size: 13,
                        color: accentColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Switched to ${widget.modeSwitchFeedback}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                    ],
                  ),
                )
              : Container(
                  key: ValueKey<String>('mode_badge_${widget.microphoneMode.name}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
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
                          fontSize: 11,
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
    final isAutoMode = widget.microphoneMode == MicrophoneMode.auto;
    final instructionText = _isListening
        ? (isAutoMode
              ? 'Listening... Pause when finished to send automatically.'
              : 'Speaking... Click the stop button when you finish your answer.')
        : (widget.isGenerating
              ? 'Please wait while the AI finishes its response...'
              : (isAutoMode
                    ? 'Auto Mode active. Speak naturally after the AI finishes.'
                    : 'Click the microphone to start answering. Speak clearly and take your time.'));
    return Column(
      children: [
        Text(
          instructionText,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: _isListening ? AppColors.error : secondaryTextColor,
          ),
        ),
        AppSpacing.h8,
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
          ),
          child: Text(
            'Tip: Hold mic or Space 2s to switch mode • Space to toggle • Esc to end',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w400,
              color: mutedTextColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _LoopingMarqueeSubtitle extends StatefulWidget {
  final String text;
  final bool isDark;

  const _LoopingMarqueeSubtitle({required this.text, required this.isDark});

  @override
  State<_LoopingMarqueeSubtitle> createState() =>
      _LoopingMarqueeSubtitleState();
}

class _LoopingMarqueeSubtitleState extends State<_LoopingMarqueeSubtitle>
    with SingleTickerProviderStateMixin {
  late final ScrollController _scrollController;
  late final Ticker _ticker;
  double _offset = 0.0;
  Duration _lastElapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _ticker = createTicker((Duration elapsed) {
      if (!mounted || !_scrollController.hasClients) return;
      final dt = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
      _lastElapsed = elapsed;
      if (dt <= 0 || dt > 0.1) return;
      _offset += dt * 36.0;
      _scrollController.jumpTo(_offset);
    })..start();
  }

  @override
  void didUpdateWidget(covariant _LoopingMarqueeSubtitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _offset = 0.0;
      _lastElapsed = Duration.zero;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final textStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: isDark
          ? AppColors.darkTextSecondary
          : AppColors.lightTextSecondary,
    );

    final screenWidth = MediaQuery.of(context).size.width;
    final maxPillWidth = (screenWidth * 0.72).clamp(240.0, 680.0);

    return Container(
      constraints: BoxConstraints(maxWidth: maxPillWidth),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkCard.withValues(alpha: 0.75)
            : AppColors.lightCard.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: SizedBox(
        height: 20,
        child: ClipRect(
          child: ShaderMask(
            shaderCallback: (Rect bounds) {
              return const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  Colors.black,
                  Colors.black,
                  Colors.transparent,
                ],
                stops: [0.0, 0.07, 0.93, 1.0],
              ).createShader(bounds);
            },
            blendMode: BlendMode.dstIn,
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: false),
              child: ListView.builder(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, index) {
                  return Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.text, style: textStyle, maxLines: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0),
                          child: Text('•', style: textStyle),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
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
            final offsetY = bounce > 0 ? -bounce * 4.5 : 0.0;

            return Container(
              margin: EdgeInsets.only(
                left: index == 0 ? 3.0 : 2.0,
                right: 2.0,
                bottom: 2.5,
              ),
              child: Transform.translate(
                offset: Offset(0, offsetY),
                child: Container(
                  width: 3.5,
                  height: 3.5,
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
