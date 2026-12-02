import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controllers/interview_session_controller.dart';
import '../widgets/end_session_dialog.dart';
import '../../../core/constants/app_constants.dart';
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

class _InterviewSessionViewState extends State<InterviewSessionView> {
  InterviewSessionController get controller =>
      Get.find<InterviewSessionController>();

  final FocusNode _rootFocusNode = FocusNode(debugLabel: 'InterviewSessionRoot');
  bool _isSpaceDown = false;
  bool _isEscDown = false;
  bool _isShowingExitConfirmation = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_rootFocusNode.hasFocus) {
        _rootFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _rootFocusNode.dispose();
    super.dispose();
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
        _isSpaceDown = false;
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        _isEscDown = false;
      }
      return false;
    }

    // Only process initial key down to prevent duplicate/repeated triggers
    if (event is! KeyDownEvent) {
      return false;
    }

    // Never intercept keyboard shortcuts if the user is typing into any text input field
    if (_isUserTyping()) {
      return false;
    }

    // Space: Toggle microphone recording (start/stop)
    if (event.logicalKey == LogicalKeyboardKey.space) {
      if (_isSpaceDown) return true;
      _isSpaceDown = true;

      // Do not toggle mic if a dialog is currently open or session is ending/ended
      if (_isShowingExitConfirmation ||
          Get.isDialogOpen == true ||
          controller.sessionEndTime.value != null ||
          controller.isEndingSession.value) {
        return false;
      }

      controller.toggleListening();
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
                                Obx(
                                  () {
                                    final activeQuestion = controller.currentQuestionText.value.isNotEmpty
                                        ? controller.currentQuestionText.value
                                        : controller.latestAiQuestion;

                                    final isLoadingQuestion = controller.isAiGenerating.value ||
                                        (activeQuestion.isEmpty &&
                                            controller.questionErrorMessage.value.isEmpty);

                                    return InterviewMainPanel(
                                      selectedModulesText: marqueeText,
                                      elapsedTimeText: controller.formattedElapsedTimer,
                                      questionText: activeQuestion,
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
                                      sttModelLabel:
                                          controller.stt?.selectedModel.value.label,
                                      isModelReady:
                                          controller.stt?.isModelReady.value ?? false,
                                      isLoadingModel:
                                          controller.stt?.isLoadingModel.value ?? false,
                                      isDownloadingModel:
                                          controller.stt?.isDownloadingModel.value ??
                                              false,
                                      downloadProgress:
                                          controller.stt?.downloadProgress.value ?? 0.0,
                                      onMicToggle: controller.toggleListening,
                                    );
                                  },
                                ),
                                AppSpacing.h16,
                                SizedBox(
                                  height: 480,
                                  child: Obx(
                                    () => InterviewTranscriptPanel(
                                      isListening: controller.isListening.value,
                                      isTranscribing: controller.isTranscribing.value,
                                      messages: controller.transcriptMessages.toList(),
                                      timerText: controller.formattedElapsedTimer,
                                      onEndSession: controller.endSession,
                                      onCancelSession: controller.cancelSession,
                                      isGenerating: controller.isAiGenerating.value,
                                      onSendMessage: controller.sendUserMessage,
                                      textController: controller.textInputController,
                                      textFocusNode: controller.textInputFocusNode,
                                    ),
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
                                child: Obx(
                                  () {
                                    final activeQuestion = controller.currentQuestionText.value.isNotEmpty
                                        ? controller.currentQuestionText.value
                                        : controller.latestAiQuestion;

                                    final isLoadingQuestion = controller.isAiGenerating.value ||
                                        (activeQuestion.isEmpty &&
                                            controller.questionErrorMessage.value.isEmpty);

                                    return InterviewMainPanel(
                                      selectedModulesText: marqueeText,
                                      elapsedTimeText: controller.formattedElapsedTimer,
                                      questionText: activeQuestion,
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
                                      sttModelLabel:
                                          controller.stt?.selectedModel.value.label,
                                      isModelReady:
                                          controller.stt?.isModelReady.value ?? false,
                                      isLoadingModel:
                                          controller.stt?.isLoadingModel.value ?? false,
                                      isDownloadingModel:
                                          controller.stt?.isDownloadingModel.value ??
                                              false,
                                      downloadProgress:
                                          controller.stt?.downloadProgress.value ?? 0.0,
                                      onMicToggle: controller.toggleListening,
                                    );
                                  },
                                ),
                              ),
                              AppSpacing.w20,
                              SizedBox(
                                width: constraints.maxWidth > 1200 ? 380 : 320,
                                child: Obx(
                                  () => InterviewTranscriptPanel(
                                    isListening: controller.isListening.value,
                                    isTranscribing: controller.isTranscribing.value,
                                    messages: controller.transcriptMessages.toList(),
                                    timerText: controller.formattedElapsedTimer,
                                    onEndSession: controller.endSession,
                                    onCancelSession: controller.cancelSession,
                                    isGenerating: controller.isAiGenerating.value,
                                    onSendMessage: controller.sendUserMessage,
                                    textController: controller.textInputController,
                                    textFocusNode: controller.textInputFocusNode,
                                  ),
                                ),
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
