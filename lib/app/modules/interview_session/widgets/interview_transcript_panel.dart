import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/services/tts_service.dart';

class TranscriptMessage {
  final String id;
  final bool isAi;
  final String senderName;
  final String text;
  final String timestamp;

  const TranscriptMessage({
    required this.id,
    required this.isAi,
    required this.senderName,
    required this.text,
    required this.timestamp,
  });
}

class InterviewTranscriptPanel extends StatefulWidget {
  final bool isListening;
  final String? timerText;
  final VoidCallback? onEndSession;

  const InterviewTranscriptPanel({
    super.key,
    this.isListening = false,
    this.timerText,
    this.onEndSession,
  });

  @override
  State<InterviewTranscriptPanel> createState() =>
      _InterviewTranscriptPanelState();
}

class _InterviewTranscriptPanelState extends State<InterviewTranscriptPanel> {
  final ScrollController _scrollController = ScrollController();
  final bool _autoScroll = true;

  final List<TranscriptMessage> _messages = const [
    TranscriptMessage(
      id: '1',
      isAi: true,
      senderName: 'DuTalk AI',
      text:
          'Hello! Welcome to your technical interview for the Senior Flutter Developer position. Let\'s start with your architectural experience. What design patterns do you usually prefer in complex Flutter apps?',
      timestamp: '10:21 AM',
    ),
    TranscriptMessage(
      id: '2',
      isAi: false,
      senderName: 'You',
      text:
          'Hi! Thanks for having me. I usually advocate for Clean Architecture combined with BLoC or GetX depending on project scale. We strictly separate the domain, data, and presentation layers to maintain testability and modularity.',
      timestamp: '10:22 AM',
    ),
    TranscriptMessage(
      id: '3',
      isAi: true,
      senderName: 'DuTalk AI',
      text:
          'That makes complete sense. How do you approach asynchronous error handling and state propagation across those distinct layers?',
      timestamp: '10:23 AM',
    ),
    TranscriptMessage(
      id: '4',
      isAi: false,
      senderName: 'You',
      text:
          'In the domain layer, we return Either types or custom Result objects from functional programming. That way, failures are treated as first-class return types rather than uncaught exceptions.',
      timestamp: '10:23 AM',
    ),
    TranscriptMessage(
      id: '5',
      isAi: true,
      senderName: 'DuTalk AI',
      text:
          'Could you explain the architectural difference between Flutter\'s StatelessWidget and StatefulWidget, and how the Element tree manages their lifecycle during state changes?',
      timestamp: '10:24 AM',
    ),
  ];

  @override
  void didUpdateWidget(covariant InterviewTranscriptPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_autoScroll && widget.isListening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(isDark, borderColor, primaryTextColor, secondaryTextColor),

          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                itemCount: _messages.length + (widget.isListening ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index < _messages.length) {
                    final message = _messages[index];
                    return _TranscriptBubble(
                      message: message,
                      isDark: isDark,
                    );
                  } else {
                    return _LiveTranscriptionBubble(isDark: isDark);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    bool isDark,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : const Color(0xFFF8FAFC),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusMd),
        ),
        border: Border(
          bottom: BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.subtitles_outlined,
            size: 17,
            color: primaryTextColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Live Transcript',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.1,
                color: primaryTextColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: (isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A)).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              border: Border.all(
                color: (isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A)).withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'LIVE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
                  ),
                ),
              ],
            ),
          ),

          if (widget.timerText != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF222736) : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 11,
                    color: secondaryTextColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    widget.timerText!,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                      color: primaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const Spacer(),

          Tooltip(
            message: 'End Session',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: InkWell(
                onTap: () => _showEndSessionDialog(context),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: AppColors.error,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'End',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.error,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showEndSessionDialog(BuildContext context) {
    final isDark = AppColors.isDark(context);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            isDark ? AppColors.darkSurface : AppColors.lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.error,
                size: 20,
              ),
            ),
            AppSpacing.w12,
            Text(
              'End Session?',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to end this session? Your progress will be saved.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: TextButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
            child: Text(
              'Continue Practice',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.onEndSession?.call();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
            child: const Text(
              'End Session',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _TranscriptBubble extends StatelessWidget {
  final TranscriptMessage message;
  final bool isDark;

  const _TranscriptBubble({
    required this.message,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isAi = message.isAi;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final bubbleBg = isAi
        ? (isDark ? AppColors.darkCard : const Color(0xFFF1F5F9))
        : (isDark ? const Color(0xFF222736) : AppColors.primary);

    final textColor = isAi
        ? (isDark ? AppColors.darkTextPrimary : const Color(0xFF1E2433))
        : Colors.white;

    final metaColor = isAi
        ? (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)
        : (isDark
            ? AppColors.darkTextSecondary
            : Colors.white.withValues(alpha: 0.7));

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment:
            isAi ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 2,
              children: [
                Text(
                  message.senderName,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                Text(
                  message.timestamp,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: metaColor,
                  ),
                ),
                if (isAi)
                  Obx(() {
                    if (!Get.isRegistered<TtsService>()) return const SizedBox.shrink();
                    final tts = TtsService.to;
                    final isSpeakingThis = tts.isSpeaking.value && tts.currentSpeakingId.value == message.id;

                    return InkWell(
                      onTap: () {
                        if (isSpeakingThis) {
                          tts.stop();
                        } else {
                          tts.speak(message.text, id: message.id);
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isSpeakingThis ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
                              size: 14,
                              color: isSpeakingThis
                                  ? AppColors.primary
                                  : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                            ),
                            if (isSpeakingThis) ...[
                              const SizedBox(width: 3),
                              const Text(
                                'Speaking',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
          Container(
            constraints: const BoxConstraints(maxWidth: 320),
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: bubbleBg,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(AppSpacing.radiusMd),
                topRight: const Radius.circular(AppSpacing.radiusMd),
                bottomLeft: Radius.circular(isAi ? 2 : AppSpacing.radiusMd),
                bottomRight: Radius.circular(isAi ? AppSpacing.radiusMd : 2),
              ),
              border: isAi
                  ? Border.all(color: borderColor, width: 1)
                  : Border.all(
                      color: isDark
                          ? const Color(0xFF333B50)
                          : const Color(0xFF384054),
                      width: 1,
                    ),
              boxShadow: isDark
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      )
                    ]
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      )
                    ],
            ),
            child: Text(
              message.text,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveTranscriptionBubble extends StatelessWidget {
  final bool isDark;

  const _LiveTranscriptionBubble({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Transcribing...',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.mic_rounded,
                  size: 12,
                  color: AppColors.error,
                ),
              ],
            ),
          ),
          Container(
            constraints: const BoxConstraints(maxWidth: 320),
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.06),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(AppSpacing.radiusMd),
                topRight: Radius.circular(AppSpacing.radiusMd),
                bottomLeft: Radius.circular(AppSpacing.radiusMd),
                bottomRight: Radius.circular(2),
              ),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.25),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.error),
                  ),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'Listening to your answer...',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
