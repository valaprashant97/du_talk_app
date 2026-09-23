import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_spacing.dart';

/// Main conversation panel on the left of the desktop Chat/Interview screen.
/// Features the AI interviewer avatar, current question card, audio playback button,
/// listening/recording visualizer, interactive microphone button, and clear speaking instructions.
class InterviewMainPanel extends StatefulWidget {
  final String questionText;
  final int questionNumber;
  final int totalQuestions;
  final String interviewerRole;
  final String? selectedModulesText;
  final ValueChanged<bool>? onMicToggle;

  const InterviewMainPanel({
    super.key,
    this.questionText =
        'Could you explain the architectural difference between Flutter\'s StatelessWidget and StatefulWidget, and how the Element tree manages their lifecycle during state changes?',
    this.questionNumber = 3,
    this.totalQuestions = 8,
    this.interviewerRole = 'Interviewer',
    this.selectedModulesText,
    this.onMicToggle,
  });

  @override
  State<InterviewMainPanel> createState() => _InterviewMainPanelState();
}

class _InterviewMainPanelState extends State<InterviewMainPanel>
    with TickerProviderStateMixin {
  bool _isListening = false;
  bool _isPlayingVoice = false;
  bool _isMicHovered = false;

  late AnimationController _pulseController;
  late AnimationController _waveController;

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
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  void _toggleMic() {
    setState(() {
      _isListening = !_isListening;
    });
    widget.onMicToggle?.call(_isListening);
  }

  void _togglePlayVoice() {
    setState(() {
      _isPlayingVoice = !_isPlayingVoice;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final mutedTextColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl,
            vertical: AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. AI Avatar Section
              _buildAiAvatarSection(isDark, primaryTextColor, secondaryTextColor),

              AppSpacing.h16,

              // Looping Marquee Subtitle (Selected Modules moving right to left)
              _LoopingMarqueeSubtitle(
                text: widget.selectedModulesText ??
                    'Mock Interview • Software Engineer • Technical • Intermediate • Flutter, Dart',
                isDark: isDark,
              ),

              AppSpacing.h20,

              // 2. Current Interview Question Card
              _buildQuestionCard(
                isDark,
                borderColor,
                primaryTextColor,
                secondaryTextColor,
              ),

              AppSpacing.h20,

              // 3. Play Voice Button
              _buildPlayVoiceButton(isDark, borderColor, primaryTextColor),

              AppSpacing.h32,

              // 4. Listening / Recording Wave Visualizer
              _buildListeningStateVisualizer(
                isDark,
                primaryTextColor,
                secondaryTextColor,
              ),

              AppSpacing.h24,

              // 5. Large Microphone Action Button
              _buildMicrophoneButton(isDark),

              AppSpacing.h20,

              // 6. Speaking Instructions & Shortcut Hint
              _buildInstructions(isDark, secondaryTextColor, mutedTextColor),
            ],
          ),
        ),
      ),
    );
  }

  /// 1. AI Avatar with status badge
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
            // Outer breathing glow ring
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
                      color: (isDark
                              ? AppColors.primaryLight
                              : AppColors.primary)
                          .withValues(
                              alpha: 0.08 + (_pulseController.value * 0.06)),
                    ),
                  ),
                );
              },
            ),
            // Middle ring
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? const Color(0xFF1E2433)
                    : const Color(0xFFF1F5F9),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF333B50)
                      : const Color(0xFFCBD5E1),
                  width: 2,
                ),
              ),
              child: Center(
                child: Icon(
                  Icons.smart_toy_rounded,
                  size: 40,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.primary,
                ),
              ),
            ),
            // Online status indicator dot
            Positioned(
              bottom: 4,
              right: 6,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.success.withValues(alpha: 0.4),
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        AppSpacing.h12,
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF222736)
                : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            border: Border.all(
              color: isDark
                  ? AppColors.darkBorder
                  : AppColors.lightBorder,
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

  /// 2. Current Interview Question Card
  Widget _buildQuestionCard(
    bool isDark,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 680),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                )
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                )
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Icon(
              Icons.format_quote_rounded,
              size: 24,
              color: isDark
                  ? AppColors.darkBorder
                  : const Color(0xFFCBD5E1),
            ),
          ),
          AppSpacing.h4,
          Text(
            widget.questionText,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
              height: 1.5,
              letterSpacing: -0.2,
              color: primaryTextColor,
            ),
          ),
        ],
      ),
    );
  }

  /// 3. Play Voice Button
  Widget _buildPlayVoiceButton(
    bool isDark,
    Color borderColor,
    Color primaryTextColor,
  ) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: _togglePlayVoice,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: _isPlayingVoice
                ? (isDark
                    ? const Color(0xFF222736)
                    : const Color(0xFFE2E8F0))
                : (isDark ? AppColors.darkCard : Colors.white),
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            border: Border.all(
              color: _isPlayingVoice
                  ? (isDark
                      ? AppColors.primaryLight
                      : AppColors.primary)
                  : borderColor,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _isPlayingVoice
                    ? Icons.pause_rounded
                    : Icons.volume_up_rounded,
                size: 16,
                color: primaryTextColor,
              ),
              const SizedBox(width: 8),
              Text(
                _isPlayingVoice ? 'Pause Audio' : 'Play Question Audio',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: primaryTextColor,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '• 0:14',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 4. Listening / Recording state visualizer with animated wave bars
  Widget _buildListeningStateVisualizer(
    bool isDark,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: _isListening
            ? AppColors.error.withValues(alpha: 0.08)
            : (isDark ? AppColors.darkCard : const Color(0xFFF1F5F9)),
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
            // Equalizer Sound Wave Bars
            _buildSoundWaveEqualizer(isDark),
          ] else ...[
            Icon(
              Icons.mic_none_rounded,
              size: 16,
              color: secondaryTextColor,
            ),
            const SizedBox(width: 8),
            Text(
              'Microphone ready — Tap to speak',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: secondaryTextColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Animated Sound Wave Equalizer
  Widget _buildSoundWaveEqualizer(bool isDark) {
    return AnimatedBuilder(
      animation: _waveController,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(7, (index) {
            final wavePhase = (_waveController.value * 2 * math.pi) + (index * 0.8);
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

  /// 5. Large Microphone Button
  Widget _buildMicrophoneButton(bool isDark) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isMicHovered = true),
      onExit: (_) => setState(() => _isMicHovered = false),
      child: GestureDetector(
        onTap: _toggleMic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _isListening
                ? AppColors.error
                : (isDark
                    ? (_isMicHovered
                        ? const Color(0xFF2A3144)
                        : const Color(0xFF222736))
                    : (_isMicHovered
                        ? const Color(0xFF1E2433)
                        : AppColors.primary)),
            border: Border.all(
              color: _isListening
                  ? AppColors.error.withValues(alpha: 0.6)
                  : (isDark ? const Color(0xFF384259) : const Color(0xFF384054)),
              width: 2.5,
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
                              alpha: _isMicHovered ? 0.35 : 0.2),
                      blurRadius: _isMicHovered ? 18 : 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Center(
            child: Icon(
              _isListening ? Icons.stop_rounded : Icons.mic_rounded,
              size: 34,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  /// 6. Clear Speaking Instructions & Keyboard Shortcut Hint
  Widget _buildInstructions(
    bool isDark,
    Color secondaryTextColor,
    Color mutedTextColor,
  ) {
    return Column(
      children: [
        Text(
          _isListening
              ? 'Speaking... Click the stop button when you finish your answer.'
              : 'Click the microphone to start answering. Speak clearly and take your time.',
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
            color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
          ),
          child: Text(
            'Tip: Press Space to toggle mic • Esc to pause session',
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

/// Looping marquee subtitle that scrolls selected modules from right to left smoothly,
/// using a sequential ListView.builder to completely prevent text collision or overlapping.
class _LoopingMarqueeSubtitle extends StatefulWidget {
  final String text;
  final bool isDark;

  const _LoopingMarqueeSubtitle({
    required this.text,
    required this.isDark,
  });

  @override
  State<_LoopingMarqueeSubtitle> createState() => _LoopingMarqueeSubtitleState();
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
      _offset += dt * 36.0; // 36 pixels per second continuous scrolling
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
      color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
    );

    final screenWidth = MediaQuery.of(context).size.width;
    final maxPillWidth = (screenWidth * 0.72).clamp(240.0, 500.0);

    return Container(
      constraints: BoxConstraints(maxWidth: maxPillWidth),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1C202C).withValues(alpha: 0.75)
            : const Color(0xFFF1F5F9).withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(
          color: isDark
              ? const Color(0xFF262B38)
              : const Color(0xFFE2E8F0),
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
              behavior:
                  ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: ListView.builder(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, index) {
                  return Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.text,
                          style: textStyle,
                          maxLines: 1,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0),
                          child: Text(
                            '•',
                            style: textStyle,
                          ),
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
