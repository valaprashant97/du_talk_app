import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../services/tts_service.dart';
import '../../../data/models/transcript_message.dart';
import 'end_session_dialog.dart';
export '../../../data/models/transcript_message.dart';

class InterviewTranscriptPanel extends StatefulWidget {
  final bool isListening;
  final bool isTranscribing;
  final bool isGenerating;
  final bool isConversationMode;
  final List<TranscriptMessage>? messages;
  final String? timerText;
  final VoidCallback? onEndSession;
  final VoidCallback? onCancelSession;
  final bool? canEndSession;
  final int minUserMessages;
  final ValueChanged<String>? onSendMessage;
  final TextEditingController? textController;
  final FocusNode? textFocusNode;

  const InterviewTranscriptPanel({
    super.key,
    this.isListening = false,
    this.isTranscribing = false,
    this.isGenerating = false,
    this.isConversationMode = false,
    this.messages,
    this.timerText,
    this.onEndSession,
    this.onCancelSession,
    this.canEndSession,
    this.minUserMessages = 10,
    this.onSendMessage,
    this.textController,
    this.textFocusNode,
  });

  @override
  State<InterviewTranscriptPanel> createState() =>
      _InterviewTranscriptPanelState();
}

class _InterviewTranscriptPanelState extends State<InterviewTranscriptPanel> {
  final ScrollController _scrollController = ScrollController();
  late final TextEditingController _internalTextController = TextEditingController();
  late final FocusNode _internalFocusNode = FocusNode();
  TextEditingController get _textController => widget.textController ?? _internalTextController;
  FocusNode get _textFocusNode => widget.textFocusNode ?? _internalFocusNode;
  final bool _autoScroll = true;

  List<TranscriptMessage> get _messages => widget.messages ?? const [];

  @override
  void didUpdateWidget(covariant InterviewTranscriptPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final messagesChanged =
        (widget.messages?.length ?? 0) != (oldWidget.messages?.length ?? 0);
    final oldLastText = (oldWidget.messages?.isNotEmpty == true)
        ? oldWidget.messages!.last.text
        : '';
    final newLastText =
        (widget.messages?.isNotEmpty == true) ? widget.messages!.last.text : '';
    final lastTextChanged = oldLastText != newLastText;
    if (_autoScroll &&
        (widget.isListening ||
            widget.isTranscribing ||
            widget.isGenerating ||
            messagesChanged ||
            lastTextChanged)) {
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
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    _scrollController.dispose();
    if (widget.textController == null) {
      _internalTextController.dispose();
    }
    if (widget.textFocusNode == null) {
      _internalFocusNode.dispose();
    }
    super.dispose();
  }

  void _handleSend() {
    if (widget.isTranscribing || widget.isGenerating) return;
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    widget.onSendMessage?.call(text);
    _textController.clear();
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

    final showLiveBubble = widget.isListening || widget.isTranscribing;
    // Once the current turn's AI reply bubble starts streaming into _messages,
    // update that single bubble in place instead of rendering a second
    // "Thinking..." DuTalk AI bubble underneath it.
    final hasStreamingAiBubble =
        widget.isGenerating && _messages.isNotEmpty && _messages.last.isAi;
    final showThinkingBubble = widget.isGenerating && !hasStreamingAiBubble;
    final extraCount = (showLiveBubble ? 1 : 0) + (showThinkingBubble ? 1 : 0);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(
            isDark,
            borderColor,
            primaryTextColor,
            secondaryTextColor,
          ),

          Expanded(
            child: _messages.isEmpty && extraCount == 0
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 32,
                            color: secondaryTextColor.withValues(alpha: 0.5),
                          ),
                          AppSpacing.h12,
                          Text(
                            'Starting conversation...',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                itemCount: _messages.length + extraCount,
                itemBuilder: (context, index) {
                  if (index < _messages.length) {
                    final message = _messages[index];
                    final isStreamingThis =
                        hasStreamingAiBubble && index == _messages.length - 1;
                    return _TranscriptBubble(
                      message: message,
                      isDark: isDark,
                      isStreaming: isStreamingThis,
                      streamingLabel: widget.isConversationMode
                          ? 'Typing...'
                          : 'Formulating...',
                    );
                  } else if (showLiveBubble && index == _messages.length) {
                    return _LiveTranscriptionBubble(
                      isDark: isDark,
                      isTranscribing: widget.isTranscribing,
                    );
                  } else {
                    return _AiThinkingBubble(isDark: isDark);
                  }
                },
              ),
            ),
          ),

          if (widget.onSendMessage != null)
            _buildTextInputBar(
              isDark,
              borderColor,
              primaryTextColor,
              secondaryTextColor,
            ),
        ],
      ),
    );
  }

  Widget _buildTextInputBar(
    bool isDark,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    final isBlocked = widget.isTranscribing || widget.isGenerating;
    final generatingHint = widget.isConversationMode
        ? 'AI is formulating a response...'
        : 'AI is formulating next question...';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppSpacing.radiusMd),
        ),
        border: Border(top: BorderSide(color: borderColor, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              focusNode: _textFocusNode,
              enabled: !isBlocked,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _handleSend(),
              style: TextStyle(
                fontSize: 13,
                color: primaryTextColor,
              ),
              decoration: InputDecoration(
                hintText: widget.isListening
                    ? 'Listening... Speak your answer'
                    : (widget.isTranscribing
                        ? 'Transcribing speech...'
                        : (widget.isGenerating
                            ? generatingHint
                            : 'Type your answer...')),
                hintStyle: TextStyle(
                  fontSize: 12.5,
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.primaryLight : AppColors.primary,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Send Answer',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: isBlocked ? null : _handleSend,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isBlocked
                        ? (isDark ? AppColors.darkActiveItemBg : AppColors.lightBorder)
                        : (isDark ? AppColors.primaryLight : AppColors.lightActiveItemBg),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: isBlocked || isDark
                        ? null
                        : Border.all(
                            color: AppColors.lightBorderSelected.withValues(alpha: 0.35),
                          ),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      size: 18,
                      color: isBlocked
                          ? (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)
                          : (isDark ? AppColors.darkBackground : AppColors.lightTextPrimary),
                    ),
                  ),
                ),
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
    final liveColor = AppColors.successFor(isDark);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusMd),
        ),
        border: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      child: Row(
        children: [
          Icon(Icons.subtitles_outlined, size: 17, color: primaryTextColor),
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
              color: liveColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
              border: Border.all(color: liveColor.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: liveColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'LIVE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: liveColor,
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
                color: isDark
                    ? AppColors.darkActiveItemBg
                    : AppColors.lightActiveItemBg,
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
                      fontSize: 12,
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
                onTap: () {
                  if (Get.isRegistered<TtsService>()) {
                    TtsService.to.stop();
                  }
                  _showEndSessionDialog(context);
                },
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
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
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    final userCount = _messages
        .where((m) => !m.isAi && m.text.trim().isNotEmpty)
        .length;
    final canEnd = widget.canEndSession ?? (userCount >= widget.minUserMessages);
    showEndSessionConfirmationDialog(
      context: context,
      canEndSession: canEnd,
      userMessageCount: userCount,
      minUserMessages: widget.minUserMessages,
      onContinuePractice: () {},
      onCancelSession: () {
        if (Get.isRegistered<TtsService>()) {
          TtsService.to.stop();
        }
        if (widget.onCancelSession != null) {
          widget.onCancelSession!();
        } else if (Get.key.currentState?.canPop() ?? false) {
          Get.back();
        }
      },
      onEndSession: () {
        if (Get.isRegistered<TtsService>()) {
          TtsService.to.stop();
        }
        widget.onEndSession?.call();
      },
    );
  }
}

class _TranscriptBubble extends StatelessWidget {
  final TranscriptMessage message;
  final bool isDark;
  final bool isStreaming;
  final String streamingLabel;

  const _TranscriptBubble({
    required this.message,
    required this.isDark,
    this.isStreaming = false,
    this.streamingLabel = 'Typing...',
  });

  @override
  Widget build(BuildContext context) {
    final isAi = message.isAi;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryAccent = isDark ? AppColors.primaryLight : AppColors.primary;

    final bubbleBg = isAi
        ? (isDark ? AppColors.darkCard : AppColors.lightCard)
        : (isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg);

    final textColor = isAi
        ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
        : (isDark ? Colors.white : AppColors.lightTextPrimary);

    final metaColor = isDark
        ? AppColors.darkTextMuted
        : AppColors.lightTextMuted;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: isAi
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.senderName,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  message.timestamp,
                  style: TextStyle(fontSize: 12, color: metaColor),
                ),
                if (isAi) ...[
                  const SizedBox(width: 8),
                  _buildTtsButton(context, isDark),
                ],
                if (isAi && isStreaming) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 10,
                    height: 10,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      valueColor: AlwaysStoppedAnimation<Color>(primaryAccent),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      streamingLabel,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w600,
                        color: primaryAccent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            constraints: const BoxConstraints(maxWidth: 320),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                          ? AppColors.darkBorder
                          : AppColors.primaryLight,
                      width: 1,
                    ),
              boxShadow: isDark
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
            ),
            child: Text(
              message.text,
              style: TextStyle(fontSize: 13, height: 1.45, color: textColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTtsButton(BuildContext context, bool isDark) {
    if (!Get.isRegistered<TtsService>()) return const SizedBox.shrink();
    final tts = TtsService.to;

    return Obx(() {
      final isSpeakingThis =
          tts.isPlaying.value && tts.currentlySpeakingId.value == message.id;

      return Tooltip(
        message: isSpeakingThis ? 'Stop reading' : 'Read aloud',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (isSpeakingThis) {
                tts.stop();
              } else {
                tts.speak(message.text, utteranceId: message.id);
              }
            },
            child: Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: isSpeakingThis
                    ? AppColors.error.withValues(alpha: 0.15)
                    : (isDark
                          ? AppColors.darkActiveItemBg
                          : AppColors.lightActiveItemBg),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isSpeakingThis
                    ? Icons.stop_circle_rounded
                    : Icons.volume_up_rounded,
                size: 13,
                color: isSpeakingThis
                    ? AppColors.error
                    : (isDark ? AppColors.primaryLight : AppColors.primary),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _LiveTranscriptionBubble extends StatelessWidget {
  final bool isDark;
  final bool isTranscribing;

  const _LiveTranscriptionBubble({
    required this.isDark,
    this.isTranscribing = false,
  });

  @override
  Widget build(BuildContext context) {
    final themeColor = isTranscribing
        ? (isDark ? AppColors.primaryLight : AppColors.primary)
        : AppColors.error;
    final headerTitle = isTranscribing ? 'Transcribing...' : 'Listening...';
    final statusText = isTranscribing ? 'Processing speech...' : 'Listening...';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Align(
        alignment: Alignment.centerRight,
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  headerTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
              ),
              Container(
                constraints: const BoxConstraints(maxWidth: 320),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: themeColor.withValues(alpha: 0.08),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppSpacing.radiusMd),
                    topRight: Radius.circular(AppSpacing.radiusMd),
                    bottomLeft: Radius.circular(AppSpacing.radiusMd),
                    bottomRight: Radius.circular(2),
                  ),
                  border: Border.all(
                    color: themeColor.withValues(alpha: 0.30),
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
                        valueColor: AlwaysStoppedAnimation<Color>(themeColor),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: themeColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiThinkingBubble extends StatelessWidget {
  final bool isDark;

  const _AiThinkingBubble({
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final themeColor = isDark ? AppColors.primaryLight : AppColors.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Align(
        alignment: Alignment.centerLeft,
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Text(
                  'DuTalk AI',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: themeColor,
                  ),
                ),
              ),
              Container(
                constraints: const BoxConstraints(maxWidth: 320),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: themeColor.withValues(alpha: 0.08),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppSpacing.radiusMd),
                    topRight: Radius.circular(AppSpacing.radiusMd),
                    bottomLeft: Radius.circular(2),
                    bottomRight: Radius.circular(AppSpacing.radiusMd),
                  ),
                  border: Border.all(
                    color: themeColor.withValues(alpha: 0.25),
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
                        valueColor: AlwaysStoppedAnimation<Color>(themeColor),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'AI Thinking...',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          color: themeColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
