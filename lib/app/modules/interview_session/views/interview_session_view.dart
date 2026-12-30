import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controllers/interview_session_controller.dart';
import '../widgets/end_session_dialog.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/stt_constants.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/enums/practice_enums.dart';
import '../../home/widgets/desktop_sidebar.dart';
import '../../session/controllers/session_controller.dart';
import '../widgets/interview_main_panel.dart';
import '../widgets/interview_transcript_panel.dart';
import '../../../services/tts_service.dart';

class InterviewSessionView extends StatefulWidget {
  const InterviewSessionView({super.key});

  @override
  State<InterviewSessionView> createState() => _InterviewSessionViewState();
}

class _InterviewSessionViewState extends State<InterviewSessionView>
    with WidgetsBindingObserver {
  InterviewSessionController get controller =>
      Get.find<InterviewSessionController>();

  final FocusNode _rootFocusNode = FocusNode(debugLabel: 'InterviewSessionRoot');
  bool _isSpaceDown = false;
  bool _isSpaceModeHoldActive = false;
  bool _spaceModeSwitched = false;
  Timer? _spaceHoldThresholdTimer;
  Timer? _spaceModeSwitchTimer;
  bool _isEscDown = false;
  bool _isShowingExitConfirmation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_rootFocusNode.hasFocus) {
        _rootFocusNode.requestFocus();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      controller.onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelSpaceHoldTimers();
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _rootFocusNode.dispose();
    super.dispose();
  }

  void _cancelSpaceHoldTimers() {
    _spaceHoldThresholdTimer?.cancel();
    _spaceHoldThresholdTimer = null;
    _spaceModeSwitchTimer?.cancel();
    _spaceModeSwitchTimer = null;
    if (_isSpaceModeHoldActive && mounted) {
      setState(() => _isSpaceModeHoldActive = false);
    } else {
      _isSpaceModeHoldActive = false;
    }
  }

  bool _isUserTyping() {
    final focused = FocusManager.instance.primaryFocus;
    final context = focused?.context;
    if (context == null) return false;
    return context.widget is EditableText ||
        context.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (!mounted) return false;

    // Reset key state on KeyUpEvent
    if (event is KeyUpEvent) {
      if (event.logicalKey == LogicalKeyboardKey.space) {
        if (!_isSpaceDown) return false;
        final wasHoldActive = _isSpaceModeHoldActive;
        final didSwitchMode = _spaceModeSwitched;
        _isSpaceDown = false;
        _spaceModeSwitched = false;
        _cancelSpaceHoldTimers();

        // Short Space press (< 500 ms) toggles mic; longer aborted holds do nothing
        if (!wasHoldActive && !didSwitchMode) {
          if (!_isShowingExitConfirmation &&
              Get.isDialogOpen != true &&
              controller.sessionEndTime.value == null &&
              !controller.isEndingSession.value) {
            controller.toggleListening();
          }
        }
        return true;
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        _isEscDown = false;
      }
      return false;
    }

    // Ignore key repeats for Space while holding for 2s mode switch
    if (event is KeyRepeatEvent && event.logicalKey == LogicalKeyboardKey.space) {
      return _isSpaceDown;
    }

    // Only process initial key down to prevent duplicate/repeated triggers
    if (event is! KeyDownEvent) {
      return false;
    }

    // Recheck mic availability after hardware mute keys without blocking the OS.
    if (event.logicalKey == LogicalKeyboardKey.f4 ||
        event.logicalKey == LogicalKeyboardKey.microphoneToggle ||
        event.logicalKey == LogicalKeyboardKey.microphoneVolumeMute) {
      controller.onMicrophoneHardwareKeyPressed();
      return false;
    }

    // Never intercept keyboard shortcuts if the user is typing into any text input field
    if (_isUserTyping()) {
      return false;
    }

    // Space: Short press toggles mic; holding for 2s switches Manual/Auto mode
    if (event.logicalKey == LogicalKeyboardKey.space) {
      if (_isSpaceDown) return true;

      // Do not handle Space if a dialog is open or session is ending/ended
      if (_isShowingExitConfirmation ||
          Get.isDialogOpen == true ||
          controller.sessionEndTime.value != null ||
          controller.isEndingSession.value) {
        return false;
      }

      _isSpaceDown = true;
      _spaceModeSwitched = false;
      _cancelSpaceHoldTimers();

      const holdThresholdMs = 500;
      _spaceHoldThresholdTimer = Timer(
        const Duration(milliseconds: holdThresholdMs),
        () {
          if (!mounted || !_isSpaceDown) return;
          if (_isShowingExitConfirmation ||
              Get.isDialogOpen == true ||
              controller.sessionEndTime.value != null ||
              controller.isEndingSession.value ||
              controller.isTranscribing.value) {
            return;
          }
          setState(() => _isSpaceModeHoldActive = true);
          _spaceModeSwitchTimer = Timer(
            const Duration(
              milliseconds:
                  SttConstants.modeSwitchHoldDurationMs - holdThresholdMs,
            ),
            () {
              if (!mounted || !_isSpaceDown) return;
              _spaceModeSwitched = true;
              _cancelSpaceHoldTimers();
              HapticFeedback.mediumImpact();
              controller.toggleMicrophoneMode();
            },
          );
        },
      );
      return true;
    }

    // Esc: Open End Session confirmation dialog
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (_isEscDown) return true;
      _isEscDown = true;

      // Do not open another confirmation dialog if one is already open
      if (_isShowingExitConfirmation || Get.isDialogOpen == true) {
        return true;
      }

      controller.stopSpeech();
      _showExitConfirmation(context);
      return true;
    }

    // Optional Ctrl+P shortcut: Toggle pause
    final isControlPressed = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (isControlPressed && event.logicalKey == LogicalKeyboardKey.keyP) {
      controller.togglePause();
      return true;
    }

    return false;
  }

  void _showExitConfirmation(BuildContext context, {SidebarTab? targetTab}) {
    if (_isShowingExitConfirmation || Get.isDialogOpen == true) return;
    _isShowingExitConfirmation = true;
    controller.stopSpeech();
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    showEndSessionConfirmationDialog(
      context: context,
      canEndSession: controller.canEndSessionForFeedback,
      userMessageCount: controller.userMessageCount,
      minUserMessages: InterviewSessionController.minUserMessagesForFeedback,
      onContinuePractice: () {
        // Closes dialog and resumes practice
      },
      onCancelSession: () {
        controller.stopSpeech();
        if (Get.isRegistered<TtsService>()) {
          TtsService.to.stop();
        }
        controller.cancelSession(navigateToTab: targetTab);
      },
      onEndSession: () {
        controller.stopSpeech();
        if (Get.isRegistered<TtsService>()) {
          TtsService.to.stop();
        }
        controller.endSession();
      },
    ).then((_) {
      if (mounted) {
        _isShowingExitConfirmation = false;
      }
    });
  }

  Widget _buildMainPanelSection(String marqueeText, String activeRole, bool isConversationMode) {
    return Obx(
      () {
        final activeQuestion = controller.currentQuestionText.value.isNotEmpty
            ? controller.currentQuestionText.value
            : (controller.isAiGenerating.value
                ? ''
                : controller.latestAiQuestion);

        final isLoadingQuestion =
            (controller.isAiGenerating.value && activeQuestion.isEmpty) ||
                (activeQuestion.isEmpty &&
                    controller.questionErrorMessage.value.isEmpty);

        return InterviewMainPanel(
          selectedModulesText: marqueeText,
          elapsedTimeText: controller.formattedElapsedTimer,
          questionText: activeQuestion,
          questionUtteranceId: controller.currentQuestionUtteranceId.value,
          isLoadingQuestion: isLoadingQuestion,
          questionErrorMessage: controller.questionErrorMessage.value.isNotEmpty
              ? controller.questionErrorMessage.value
              : null,
          onRetryQuestion: controller.retryQuestion,
          interviewerRole: controller.interviewerRole.value.isNotEmpty
              ? controller.interviewerRole.value
              : activeRole,
          questionNumber: controller.questionNumber.value,
          totalQuestions: controller.totalQuestions.value,
          isListening: controller.isListening.value,
          isTranscribing: controller.isTranscribing.value,
          isGenerating: controller.isAiGenerating.value,
          isConversationMode: isConversationMode,
          microphoneMode: controller.microphoneMode.value,
          modeSwitchFeedback: controller.modeSwitchFeedback.value,
          onMicrophoneModeSwitch: controller.toggleMicrophoneMode,
          isModeHoldActive: _isSpaceModeHoldActive,
          sttModelLabel: controller.stt?.selectedModel.value.label,
          isModelReady: controller.stt?.isModelReady.value ?? false,
          isLoadingModel: controller.stt?.isLoadingModel.value ?? false,
          isDownloadingModel: controller.stt?.isDownloadingModel.value ?? false,
          downloadProgress: controller.stt?.downloadProgress.value ?? 0.0,
          onMicToggle: controller.toggleListening,
        );
      },
    );
  }

  Widget _buildTranscriptPanelSection(bool isConversationMode) {
    return Obx(
      () => InterviewTranscriptPanel(
        isListening: controller.isListening.value,
        isTranscribing: controller.isTranscribing.value,
        messages: controller.transcriptMessages.toList(),
        timerText: controller.formattedElapsedTimer,
        onEndSession: controller.endSession,
        onCancelSession: controller.cancelSession,
        canEndSession: controller.canEndSessionForFeedback,
        minUserMessages: InterviewSessionController.minUserMessagesForFeedback,
        isGenerating: controller.isAiGenerating.value,
        isConversationMode: isConversationMode,
        onSendMessage: controller.sendUserMessage,
        textController: controller.textInputController,
        textFocusNode: controller.textInputFocusNode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bgColor =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;

    final sessionCtrl = Get.isRegistered<SessionController>()
        ? Get.find<SessionController>()
        : null;

    return Focus(
      focusNode: _rootFocusNode,
      autofocus: true,
      child: Obx(
        () => PopScope(
          canPop: controller.sessionEndTime.value != null,
          onPopInvokedWithResult: (didPop, result) {
            controller.stopSpeech();
            if (didPop) return;
            _showExitConfirmation(context);
          },
          child: Scaffold(
              backgroundColor: bgColor,
              body: Row(
                children: [
                  DesktopSidebar(
                    onTabSelected: (tab) {
                      controller.stopSpeech();
                      if (Get.isRegistered<TtsService>()) {
                        TtsService.to.stop();
                      }
                      _showExitConfirmation(context, targetTab: tab);
                    },
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompact = constraints.maxWidth < 860;

                        final isEnglish = sessionCtrl?.selectedModule.value ==
                            PracticeModule.englishConversation;

                        final marqueeText = sessionCtrl != null
                            ? sessionCtrl.selectedModulesMarqueeText
                            : ('Module Not Selected');

                        final defaultRole = isEnglish ? 'English Conversation' : 'Mock Interview';
                        final activeRole = controller.interviewerRole.value.isNotEmpty
                            ? controller.interviewerRole.value
                            : defaultRole;

                        if (isCompact) {
                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              children: [
                                _buildMainPanelSection(
                                  marqueeText,
                                  activeRole,
                                  isEnglish,
                                ),
                                AppSpacing.h16,
                                SizedBox(
                                  height: 480,
                                  child: _buildTranscriptPanelSection(
                                    isEnglish,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                flex: 6,
                                child: _buildMainPanelSection(
                                  marqueeText,
                                  activeRole,
                                  isEnglish,
                                ),
                              ),
                              AppSpacing.w20,
                              SizedBox(
                                width: constraints.maxWidth > 1200 ? 380 : 320,
                                child: _buildTranscriptPanelSection(isEnglish),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  }
}
