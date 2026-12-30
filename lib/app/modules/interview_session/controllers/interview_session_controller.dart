import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../ai/ai_client.dart';
import '../../../ai/agents/english_partner_agent.dart';
import '../../../ai/agents/interview_agent.dart';
import '../../../ai/conversation_agent.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/stt_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/text_sanitizer.dart';
import '../../../core/utils/transcript_validator.dart';
import '../../../core/widgets/app_progress_dialog.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../data/enums/ai_provider.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/app_database_service.dart';
import '../../../data/database/daos/session_metrics_dao.dart';
import '../../../data/models/chat_session_item.dart';
import '../../../data/models/transcript_message.dart';
import '../../../routes/app_routes.dart';
import '../../home/controllers/home_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../progress/controllers/progress_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../../services/ai_service.dart';
import '../../../services/prompt_templates.dart';
import '../../../services/transcript_evaluator.dart';
import '../../../services/tts_service.dart';
import '../../../services/whisper_stt_service.dart';

class InterviewSessionController extends GetxController {
  static const int minUserMessagesForFeedback = 10;

  final RxBool isListening = false.obs;
  final RxBool isTranscribing = false.obs;
  final Rx<DateTime> sessionStartTime = DateTime.now().obs;
  final Rxn<DateTime> sessionEndTime = Rxn<DateTime>();
  final Rx<Duration> elapsedDuration = Duration.zero.obs;
  final RxBool isPaused = false.obs;
  final RxBool isEndingSession = false.obs;

  Timer? _timer;

  // Transcript messages come only from the active session or persisted data.
  late final RxList<TranscriptMessage> transcriptMessages =
      <TranscriptMessage>[].obs;

  // --- Dynamic Question & Role State ---
  final RxString currentQuestionText = ''.obs;
  final RxnString currentQuestionUtteranceId = RxnString();
  final RxString questionErrorMessage = ''.obs;
  String? _lastFailedUserMessage;
  final RxInt questionNumber = 1.obs;
  final RxInt totalQuestions = 8.obs;
  final RxString interviewerRole = 'Mock Interview'.obs;
  final TextEditingController textInputController = TextEditingController();
  final FocusNode textInputFocusNode = FocusNode(
    debugLabel: 'InterviewAnswerInput',
  );
  bool _isTextInputDisposed = false;
  bool _isMicActionInProgress = false;
  bool _cancelPendingMicStart = false;
  int _micSessionGeneration = 0;
  String? _lastSubmittedNormalizedText;
  DateTime? _lastSubmittedAt;
  String activeSessionId = '';
  int _sessionInitGeneration = 0;
  final RxnString transientMicHint = RxnString();
  final RxBool isMicrophoneAvailable = true.obs;
  final Rx<MicrophoneMode> microphoneMode = MicrophoneMode.manual.obs;
  final RxnString modeSwitchFeedback = RxnString();
  Timer? _modeFeedbackTimer;
  Timer? _micRecheckTimer;
  Timer? _micKeyRecheckTimer;
  bool _isRecheckingMic = false;

  bool get isAutoMicMode => microphoneMode.value == MicrophoneMode.auto;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  String get latestAiQuestion {
    for (int i = transcriptMessages.length - 1; i >= 0; i--) {
      if (transcriptMessages[i].isAi) {
        return transcriptMessages[i].text;
      }
    }
    return '';
  }

  WhisperSttService? get stt =>
      Get.isRegistered<WhisperSttService>() ? WhisperSttService.to : null;

  AiService? get ai => Get.isRegistered<AiService>() ? AiService.to : null;
  final RxBool isAiGenerating = false.obs;

  ConversationAgent? _agent;
  int _turnEpoch = 0;

  bool get _useCustomAiServiceOverride =>
      ai != null && ai!.runtimeType != AiService;

  ConversationAgent? _ensureAgent({
    SessionController? sessionCtrl,
    String? candidateName,
  }) {
    final aiService = ai;
    if (aiService == null || _useCustomAiServiceOverride) return null;

    final session = sessionCtrl ??
        (Get.isRegistered<SessionController>()
            ? Get.find<SessionController>()
            : null);
    final targetModule =
        session?.selectedModule.value ?? PracticeModule.mockInterview;

    if (_agent != null && _agent!.module != targetModule) {
      unawaited(_agent!.close());
      _agent = null;
    }

    if (_agent == null) {
      _agent = aiService.createConversationAgent(
        sessionController: session,
        candidateName: candidateName,
        totalTargetTurns: totalQuestions.value,
        sessionCacheKey: activeSessionId.isNotEmpty ? activeSessionId : null,
      );
      if (transcriptMessages.isNotEmpty) {
        _agent!.loadTranscript(transcriptMessages.toList());
      }
    }
    return _agent;
  }

  void _cancelActiveAiTurn() {
    _turnEpoch++;
    _agent?.cancelActiveRequest();
    isAiGenerating.value = false;
  }

  @override
  void onInit() {
    super.onInit();
    _bindTtsVoiceCallbacks();
    _bindSttCallbacks();
    if (!_isTestEnv && !kIsWeb && Platform.isWindows) {
      unawaited(checkMicrophoneAvailability(showDisabledSnackbar: false));
    }

    final args = Get.arguments;
    if (args is Map && args['isNewSession'] == true) {
      initNewSession();
    } else if (args is Map && args['sessionId'] != null) {
      final passedId = args['sessionId'].toString();
      activeSessionId = passedId;
      unawaited(_resumeSessionFromDb(passedId));
    } else if (args is ChatSessionItem) {
      activeSessionId = args.id;
      unawaited(_resumeSessionFromDb(args.id));
    } else {
      _loadTranscriptsFromDbIfAvailable();
      if (transcriptMessages.isEmpty) {
        initNewSession();
      } else {
        _initRoleAndQuestionDefaults();
        startSession();
      }
    }
  }

  void _bindTtsVoiceCallbacks() {
    if (!Get.isRegistered<TtsService>()) return;
    final tts = TtsService.to;
    tts.onBeforeSpeak = () {
      // Enforce strict mic / TTS mutual exclusion
      if (isListening.value) {
        isListening.value = false;
        if (!_isTestEnv && stt != null && stt!.sttState.value.isRecording) {
          unawaited(stt!.cancelRecording());
        }
      }
    };
    tts.onTurnSpeechCompleted = _handleAiSpeechCompleted;
  }

  void _bindSttCallbacks() {
    final sttService = stt;
    if (sttService == null) return;
    sttService.setAutoEndOnSpeechSilence(isAutoMicMode);
    sttService.onSilenceAutoStop = () {
      unawaited(_handleSilenceAutoStop());
    };
    sttService.onSpeechEndDetected = () {
      unawaited(_handleAutoSpeechEnd());
    };
  }

  Future<void> _handleAutoSpeechEnd() async {
    if (isClosed ||
        !isAutoMicMode ||
        isEndingSession.value ||
        sessionEndTime.value != null ||
        !isListening.value ||
        isTranscribing.value ||
        isAiGenerating.value ||
        _isMicActionInProgress) {
      return;
    }
    _isMicActionInProgress = true;
    try {
      await stopListeningAndTranscribe();
    } finally {
      _isMicActionInProgress = false;
    }
  }

  /// Switches between Manual and Auto microphone modes (triggered by 2s hold).
  /// Preserves the active session and conversation cleanly.
  Future<void> toggleMicrophoneMode() async {
    final nextMode = isAutoMicMode
        ? MicrophoneMode.manual
        : MicrophoneMode.auto;
    await setMicrophoneMode(nextMode);
  }

  Future<void> setMicrophoneMode(MicrophoneMode nextMode) async {
    if (isClosed ||
        isEndingSession.value ||
        sessionEndTime.value != null ||
        microphoneMode.value == nextMode) {
      return;
    }

    microphoneMode.value = nextMode;
    stt?.setAutoEndOnSpeechSilence(isAutoMicMode);
    transientMicHint.value = null;

    _modeFeedbackTimer?.cancel();
    modeSwitchFeedback.value = nextMode.label;
    _modeFeedbackTimer = Timer(const Duration(seconds: 2), () {
      if (!isClosed) {
        modeSwitchFeedback.value = null;
      }
    });

    // Cancel any active listening session cleanly before activating the new mode
    _cancelActiveAiTurn();
    stopSpeech();
    if (isListening.value || (stt?.sttState.value.isRecording ?? false)) {
      _micSessionGeneration++;
      _cancelPendingMicStart = true;
      isListening.value = false;
      try {
        await stt?.cancelRecording();
      } catch (_) {}
    }

    // If switched to Auto Mode while ready to speak, activate mic automatically
    final ttsPlaying =
        Get.isRegistered<TtsService>() && TtsService.to.isPlaying.value;
    if (isAutoMicMode &&
        !isPaused.value &&
        !isAiGenerating.value &&
        !isTranscribing.value &&
        !ttsPlaying &&
        !_isMicActionInProgress &&
        !textInputFocusNode.hasFocus &&
        (_isTextInputDisposed || textInputController.text.trim().isEmpty) &&
        (stt?.isModelReady.value == true)) {
      unawaited(startListening());
    }
  }

  bool get _shouldExpectLatinScript {
    final sessionCtrl = Get.isRegistered<SessionController>()
        ? Get.find<SessionController>()
        : null;
    if (sessionCtrl == null ||
        sessionCtrl.selectedModule.value != PracticeModule.englishConversation) {
      return true;
    }
    return sessionCtrl.selectedDialect.value == LanguageDialect.english;
  }

  Future<void> _handleSilenceAutoStop() async {
    if (isClosed ||
        isEndingSession.value ||
        sessionEndTime.value != null ||
        !isListening.value ||
        isTranscribing.value) {
      return;
    }
    _micSessionGeneration++;
    _cancelPendingMicStart = false;
    isListening.value = false;
    isTranscribing.value = false;
    try {
      await stt?.cancelRecording();
    } catch (_) {}

    transientMicHint.value = SttConstants.silenceTimeoutHint;
    debugPrint(
      '[InterviewSessionController] Mic auto-stopped cleanly after extended silence.',
    );
    if (!_isTestEnv) {
      AppSnackbar.show(SttConstants.silenceTimeoutHint);
    }
  }

  Future<void> _stopTtsAndSettle() async {
    if (Get.isRegistered<TtsService>()) {
      final tts = TtsService.to;
      final wasPlaying = tts.isPlaying.value;
      await tts.stop();
      if (wasPlaying && !_isTestEnv) {
        await Future<void>.delayed(
          const Duration(milliseconds: SttConstants.postTtsResumeDelayMs),
        );
      }
    }
  }

  void _handleAiSpeechCompleted() {
    if (!isAutoMicMode ||
        isClosed ||
        isPaused.value ||
        isEndingSession.value ||
        sessionEndTime.value != null ||
        isAiGenerating.value ||
        isTranscribing.value ||
        isListening.value ||
        _isMicActionInProgress) {
      return;
    }

    // Do not interrupt if the user is typing in the transcript text field
    if (textInputFocusNode.hasFocus ||
        (!_isTextInputDisposed && textInputController.text.trim().isNotEmpty)) {
      return;
    }

    // Auto-enable the mic after a brief post-TTS echo-settle delay when ready
    if (stt?.isModelReady.value == true) {
      if (_isTestEnv) {
        unawaited(startListening());
      } else {
        Future<void>.delayed(
          const Duration(milliseconds: SttConstants.postTtsResumeDelayMs),
          () {
            if (isClosed ||
                isPaused.value ||
                isEndingSession.value ||
                sessionEndTime.value != null ||
                isAiGenerating.value ||
                isTranscribing.value ||
                isListening.value ||
                _isMicActionInProgress) {
              return;
            }
            if (textInputFocusNode.hasFocus ||
                (!_isTextInputDisposed &&
                    textInputController.text.trim().isNotEmpty)) {
              return;
            }
            if (stt?.isModelReady.value == true) {
              unawaited(startListening());
            }
          },
        );
      }
    }
  }

  void _initRoleAndQuestionDefaults() {
    final sessionCtrl = Get.isRegistered<SessionController>()
        ? Get.find<SessionController>()
        : null;
    final isEnglish =
        sessionCtrl?.selectedModule.value == PracticeModule.englishConversation;

    interviewerRole.value = isEnglish
        ? 'English Conversation'
        : 'Mock Interview';

    totalQuestions.value = isEnglish ? 10 : 8;
    currentQuestionText.value = latestAiQuestion;
    final aiCount = transcriptMessages.where((m) => m.isAi).length;
    questionNumber.value = math.max(1, aiCount);
  }

  Future<void> initNewSession() async {
    _sessionInitGeneration++;
    _cancelActiveAiTurn();
    stopSpeech();
    if (_agent != null) {
      unawaited(_agent!.close());
      _agent = null;
    }
    activeSessionId = 'chat_${DateTime.now().millisecondsSinceEpoch}';
    final sessionCtrl = Get.isRegistered<SessionController>()
        ? Get.find<SessionController>()
        : null;
    final isEnglish =
        sessionCtrl?.selectedModule.value == PracticeModule.englishConversation;

    interviewerRole.value = isEnglish
        ? 'English Conversation'
        : 'Mock Interview';

    totalQuestions.value = isEnglish ? 10 : 8;
    questionNumber.value = 1;
    transcriptMessages.clear();
    currentQuestionText.value = '';
    currentQuestionUtteranceId.value = null;
    questionErrorMessage.value = '';
    startSession();

    await _generateInitialQuestion();
  }

  void _upsertStreamingAiMessage({
    required String aiMsgId,
    required String text,
    required String timestamp,
  }) {
    final msg = TranscriptMessage(
      id: aiMsgId,
      isAi: true,
      senderName: 'DuTalk AI',
      text: text,
      timestamp: timestamp,
    );
    final idx = transcriptMessages.indexWhere((m) => m.id == aiMsgId);
    if (idx != -1) {
      transcriptMessages[idx] = msg;
    } else {
      transcriptMessages.add(msg);
    }
    currentQuestionText.value = text;
    currentQuestionUtteranceId.value = aiMsgId;
  }

  Future<void> _streamAiTurn({
    required Stream<String> stream,
    required String aiMsgId,
    required int turnEpoch,
    required Future<String> Function(String rawReply) onPlaceholderRetry,
    required bool isInitialTurn,
    String? failedUserInput,
  }) async {
    final msgTimestamp = DateTimeUtils.formatTime(DateTime.now());
    final tts = Get.isRegistered<TtsService>() ? TtsService.to : null;
    final streamSanitizer = StreamingTextSanitizer();
    var visibleText = '';
    var hasStartedTtsQueue = false;
    var hasQueuedAnySentence = false;

    try {
      await for (final chunk in stream) {
        if (turnEpoch != _turnEpoch ||
            isClosed ||
            isEndingSession.value ||
            sessionEndTime.value != null) {
          if (visibleText.isNotEmpty) {
            _agent?.commitAssistantReply(
              visibleText,
              interrupted: true,
              messageId: aiMsgId,
              timestamp: msgTimestamp,
            );
          } else {
            transcriptMessages.removeWhere((m) => m.id == aiMsgId);
          }
          return;
        }

        final completedSentences = streamSanitizer.addChunk(chunk);
        final liveText = streamSanitizer.currentLiveDisplayText;

        if (liveText.isNotEmpty) {
          visibleText = liveText;
          _upsertStreamingAiMessage(
            aiMsgId: aiMsgId,
            text: liveText,
            timestamp: msgTimestamp,
          );
          if (tts != null) {
            if (!hasStartedTtsQueue) {
              hasStartedTtsQueue = true;
              await tts.beginTurnSpeech(
                utteranceId: aiMsgId,
                displayText: liveText,
              );
              if (turnEpoch != _turnEpoch || isClosed) return;
            } else {
              tts.updateTurnDisplayText(liveText, utteranceId: aiMsgId);
            }
          }
        }

        if (tts != null && completedSentences.isNotEmpty) {
          if (!hasStartedTtsQueue) {
            hasStartedTtsQueue = true;
            await tts.beginTurnSpeech(
              utteranceId: aiMsgId,
              displayText: visibleText,
            );
            if (turnEpoch != _turnEpoch || isClosed) return;
          }
          for (final sentence in completedSentences) {
            hasQueuedAnySentence = true;
            unawaited(tts.enqueueSentence(sentence, utteranceId: aiMsgId));
          }
        }
      }

      if (turnEpoch != _turnEpoch ||
          isClosed ||
          isEndingSession.value ||
          sessionEndTime.value != null) {
        if (visibleText.isNotEmpty) {
          _agent?.commitAssistantReply(
            visibleText,
            interrupted: true,
            messageId: aiMsgId,
            timestamp: msgTimestamp,
          );
        }
        return;
      }

      final finished = streamSanitizer.finish();
      var finalReply = finished.fullSanitizedText.trim();
      var usedPlaceholderRetry = false;

      if (TextSanitizer.hasPlaceholderPattern(streamSanitizer.rawText)) {
        try {
          final retried = await onPlaceholderRetry(streamSanitizer.rawText);
          if (turnEpoch != _turnEpoch || isClosed) return;
          final sanitizedRetry = TextSanitizer.sanitize(retried).trim();
          if (sanitizedRetry.isNotEmpty) {
            finalReply = sanitizedRetry;
            usedPlaceholderRetry = true;
          }
        } catch (e) {
          debugPrint('[InterviewSessionController] Placeholder retry note: $e');
        }
      }

      if (finalReply.isEmpty) {
        throw AiException(
          isInitialTurn
              ? 'AI returned an empty opening question. Please retry.'
              : 'AI returned empty response.',
        );
      }

      _upsertStreamingAiMessage(
        aiMsgId: aiMsgId,
        text: finalReply,
        timestamp: msgTimestamp,
      );
      if (!isInitialTurn) {
        questionNumber.value = math.min(
          totalQuestions.value,
          questionNumber.value + 1,
        );
      }
      isAiGenerating.value = false;

      _agent?.commitAssistantReply(
        finalReply,
        interrupted: false,
        messageId: aiMsgId,
        timestamp: msgTimestamp,
      );

      if (tts != null) {
        if (usedPlaceholderRetry || !hasStartedTtsQueue) {
          playAiResponse(
            finalReply,
            utteranceId: aiMsgId,
            notifyOnComplete: true,
          );
        } else {
          tts.updateTurnDisplayText(finalReply, utteranceId: aiMsgId);
          for (final sentence in finished.finalSentences) {
            hasQueuedAnySentence = true;
            unawaited(tts.enqueueSentence(sentence, utteranceId: aiMsgId));
          }
          if (!hasQueuedAnySentence) {
            unawaited(tts.enqueueSentence(finalReply, utteranceId: aiMsgId));
          }
          tts.endTurnSpeech();
        }
      }
    } catch (e) {
      if (e is AiClientException && e.isCancelled) {
        if (visibleText.isNotEmpty) {
          _agent?.commitAssistantReply(
            visibleText,
            interrupted: true,
            messageId: aiMsgId,
            timestamp: msgTimestamp,
          );
        } else {
          transcriptMessages.removeWhere((m) => m.id == aiMsgId);
        }
        return;
      }
      if (turnEpoch != _turnEpoch || isClosed) {
        return;
      }

      debugPrint('[InterviewSessionController] Error generating AI turn: $e');
      if (hasStartedTtsQueue) {
        await tts?.stop();
      }
      if (visibleText.isEmpty) {
        transcriptMessages.removeWhere((m) => m.id == aiMsgId);
        currentQuestionText.value = '';
      }
      if (failedUserInput != null) {
        _lastFailedUserMessage = failedUserInput;
        _lastSubmittedNormalizedText = null;
        _lastSubmittedAt = null;
      }
      final errorText = e is AiException
          ? e.message
          : (e is AiClientException
              ? e.message
              : e.toString().replaceFirst('Exception: ', '').trim());
      questionErrorMessage.value = errorText.isNotEmpty
          ? errorText
          : (isInitialTurn
              ? 'Failed to generate opening question. Please retry.'
              : 'Failed to generate AI response. Please retry.');
    } finally {
      if (turnEpoch == _turnEpoch) {
        isAiGenerating.value = false;
      }
    }
  }

  Future<void> _generateInitialQuestion() async {
    if (isClosed ||
        isEndingSession.value ||
        sessionEndTime.value != null ||
        isAiGenerating.value) {
      return;
    }

    final sessionCtrl = Get.isRegistered<SessionController>()
        ? Get.find<SessionController>()
        : null;
    final candidateName = Get.isRegistered<ProfileController>()
        ? Get.find<ProfileController>().fullName
        : null;

    isAiGenerating.value = true;
    questionErrorMessage.value = '';
    currentQuestionText.value = '';

    final aiMsgId = 'ai_${DateTime.now().millisecondsSinceEpoch}';
    final turnEpoch = ++_turnEpoch;

    try {
      final aiService = ai;
      if (aiService == null || !aiService.isConfigured) {
        final provider = aiService?.activeProvider.value;
        throw AiException(
          provider == AiProvider.openRouter
              ? 'OpenRouter API key is missing. Please enter your API key in Settings.'
              : (aiService != null &&
                      provider == AiProvider.ollama &&
                      aiService.ollamaModel.value.trim().isEmpty
                  ? 'No Ollama model is selected. Open Settings, refresh installed models, and select an available model.'
                  : 'AI service is not configured. Configure an AI provider in Settings.'),
          provider: provider,
        );
      }

      final agent = _ensureAgent(
        sessionCtrl: sessionCtrl,
        candidateName: candidateName,
      );

      final Stream<String> stream = agent != null
          ? agent.open()
          : aiService.streamInitialQuestion(
              sessionController: sessionCtrl,
              candidateName: candidateName,
              totalTarget: totalQuestions.value,
            );

      await _streamAiTurn(
        stream: stream,
        aiMsgId: aiMsgId,
        turnEpoch: turnEpoch,
        isInitialTurn: true,
        onPlaceholderRetry: (raw) async {
          if (agent != null) {
            return agent.retryWithoutPlaceholders(
              rawReply: raw,
              userInput: 'Begin the session.',
            );
          }
          return raw;
        },
      );
    } catch (e) {
      if (turnEpoch != _turnEpoch || isClosed) return;
      debugPrint(
        '[InterviewSessionController] Error generating initial question: $e',
      );
      final errorText = e is AiException
          ? e.message
          : (e is AiClientException
              ? e.message
              : e.toString().replaceFirst('Exception: ', '').trim());
      questionErrorMessage.value = errorText.isNotEmpty
          ? errorText
          : 'Failed to generate opening question. Please retry.';
      isAiGenerating.value = false;
    }
  }

  void downloadModel() {
    _showModelDownloadDialog();
  }

  /// Shows download dialog if the selected voice model is missing
  void _showModelDownloadDialog() {
    final sttService = stt;
    final model = sttService?.selectedModel.value ?? WhisperSttModel.baseEn;

    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        title: Row(
          children: [
            Icon(
              Icons.download_for_offline_rounded,
              color: Get.context != null
                  ? AppColors.accent(Get.context!)
                  : AppColors.primary,
            ),
            SizedBox(width: 8),
            Text(
              'Voice Model Required',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Obx(() {
          final isDownloading = stt?.isDownloadingModel.value ?? false;
          final progress = stt?.downloadProgress.value ?? 0.0;

          if (isDownloading) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Downloading...', style: TextStyle(fontSize: 13)),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: progress > 0 ? progress : null),
                const SizedBox(height: 8),
                Text(
                  '${(progress * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.info,
                  ),
                ),
              ],
            );
          }

          return const Text(
            'Download the voice recognition model to enable microphone input.',
            style: TextStyle(fontSize: 13),
          );
        }),
        actions: [
          Obx(() {
            final isDownloading = stt?.isDownloadingModel.value ?? false;
            if (isDownloading) {
              return TextButton(
                onPressed: () {
                  stt?.cancelDownload();
                  Get.back();
                },
                child: const Text('Cancel'),
              );
            }
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => Get.back(),
                  child: const Text('Later'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                    final ok = await stt?.downloadModel(model) ?? false;
                    if (ok && (Get.isDialogOpen ?? false)) {
                      Get.back();
                    }
                  },
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Download'),
                ),
              ],
            );
          }),
        ],
      ),
      barrierDismissible: false,
    );
  }

  Future<void> retryQuestion() async {
    questionErrorMessage.value = '';
    if (_lastFailedUserMessage != null &&
        _lastFailedUserMessage!.isNotEmpty) {
      final retryMsg = _lastFailedUserMessage!;
      _lastFailedUserMessage = null;
      _lastSubmittedNormalizedText = null;
      _lastSubmittedAt = null;
      if (transcriptMessages.isNotEmpty &&
          !transcriptMessages.last.isAi &&
          transcriptMessages.last.text == retryMsg) {
        transcriptMessages.removeLast();
      }
      await submitUserMessage(retryMsg);
    } else if (transcriptMessages.isEmpty) {
      await _generateInitialQuestion();
    } else if (!transcriptMessages.last.isAi &&
        transcriptMessages.last.text.trim().isNotEmpty) {
      final retryMsg = transcriptMessages.removeLast().text;
      _lastSubmittedNormalizedText = null;
      _lastSubmittedAt = null;
      await submitUserMessage(retryMsg);
    }
  }

  Future<void> _resumeSessionFromDb(String sessionId) async {
    await _loadTranscriptsFromDbIfAvailable(explicitSessionId: sessionId);
    if (isClosed) return;
    if (transcriptMessages.isEmpty) {
      await initNewSession();
      return;
    }
    _initRoleAndQuestionDefaults();
    sessionEndTime.value = null;
    isEndingSession.value = false;
    isPaused.value = false;
    _startOrResumeTimer();
  }

  Future<void> _loadTranscriptsFromDbIfAvailable({
    String? explicitSessionId,
  }) async {
    final initGen = _sessionInitGeneration;
    final args = Get.arguments;
    String? sessionId = explicitSessionId;
    if (sessionId == null) {
      if (args is Map && args['sessionId'] != null) {
        sessionId = args['sessionId'] as String;
      } else if (args is ChatSessionItem) {
        sessionId = args.id;
      } else if (Get.isRegistered<HomeController>() &&
          HomeController.to.activeChatId.value != null) {
        sessionId = HomeController.to.activeChatId.value;
      }
    }
    if (sessionId == null || sessionId.isEmpty) return;

    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      if (initGen != _sessionInitGeneration || isClosed) return;
      final existingSession =
          await AppDatabase.instance.chatSessionDao.getSessionById(sessionId);
      if (initGen != _sessionInitGeneration || isClosed) return;
      if (existingSession != null) {
        activeSessionId = existingSession.id;
        if (existingSession.startTime != null) {
          sessionStartTime.value = existingSession.startTime!;
        }
        if (existingSession.duration > Duration.zero) {
          elapsedDuration.value = existingSession.duration;
        }
      }
      final loaded = await AppDatabase.instance.transcriptMessageDao
          .getMessagesBySessionId(sessionId);
      if (initGen != _sessionInitGeneration || isClosed) return;
      if (loaded.isNotEmpty) {
        transcriptMessages.assignAll(loaded);
        if (latestAiQuestion.isNotEmpty) {
          currentQuestionText.value = latestAiQuestion;
          final aiCount = transcriptMessages.where((m) => m.isAi).length;
          questionNumber.value = math.max(1, aiCount);
        }
      }
    } catch (e) {
      debugPrint('[InterviewSessionController] Note loading transcripts: $e');
    }
  }

  void _startOrResumeTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isPaused.value) {
        elapsedDuration.value += const Duration(seconds: 1);
      }
    });
  }

  void startSession() {
    sessionStartTime.value = DateTime.now();
    sessionEndTime.value = null;
    elapsedDuration.value = Duration.zero;
    isPaused.value = false;
    _startOrResumeTimer();
  }

  /// Resumes the active session when returning from Review & Feedback via
  /// "Remaining Session", preserving [activeSessionId], history, and elapsed time.
  void resumeAfterFeedback() {
    if (isClosed) return;
    isEndingSession.value = false;
    sessionEndTime.value = null;
    _cancelPendingMicStart = false;
    isPaused.value = false;
    _startOrResumeTimer();
  }

  void pauseSession() {
    if (isPaused.value) return;
    isPaused.value = true;
    _timer?.cancel();
    stopSpeech();
    if (stt != null && stt!.sttState.value.isRecording) {
      unawaited(stt!.cancelRecording());
    }
    isListening.value = false;
  }

  void resumeSession() {
    if (!isPaused.value) return;
    isPaused.value = false;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isPaused.value) {
        elapsedDuration.value += const Duration(seconds: 1);
      }
    });
  }

  void togglePause() {
    if (isPaused.value) {
      resumeSession();
    } else {
      pauseSession();
    }
  }

  /// Toggle microphone recording
  Future<void> toggleListening([bool? listening]) async {
    final target = listening ?? !isListening.value;

    // Allow cancelling an in-flight start immediately if the user taps Stop rapidly
    if (_isMicActionInProgress) {
      if (!target) {
        _cancelPendingMicStart = true;
        _micSessionGeneration++;
        isListening.value = false;
        unawaited(stt?.cancelRecording() ?? Future<void>.value());
      }
      return;
    }
    if (isTranscribing.value || (target && isAiGenerating.value)) return;

    if (target) {
      stopSpeech();
    }
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      isListening.value = target;
      return;
    }

    _isMicActionInProgress = true;
    try {
      if (target) {
        await startListening();
      } else {
        await stopListeningAndTranscribe();
      }
    } finally {
      _isMicActionInProgress = false;
    }
  }

  /// Verifies microphone permission and hardware availability.
  /// On Windows, detects muted endpoints, missing/disabled capture devices,
  /// and denied Privacy Consent Store entries. Starts lightweight automatic
  /// rechecking while unavailable and stops as soon as access returns.
  Future<bool> checkMicrophoneAvailability({
    bool showDisabledSnackbar = false,
  }) async {
    if (_isTestEnv) return true;
    if (_isRecheckingMic) {
      if (showDisabledSnackbar && !isMicrophoneAvailable.value) {
        AppSnackbar.show(SttConstants.microphoneDisabledMessage);
      }
      return isMicrophoneAvailable.value;
    }

    _isRecheckingMic = true;
    try {
      MicrophoneAvailabilityStatus status;
      final sttService = stt;
      if (sttService != null) {
        status = await sttService.checkMicrophoneAvailability();
      } else if (!kIsWeb && Platform.isWindows) {
        status = (await WhisperSttService.queryWindowsMicrophoneStatus()) ??
            MicrophoneAvailabilityStatus.available;
      } else {
        final permStatus = await Permission.microphone.status;
        status = permStatus.isGranted
            ? MicrophoneAvailabilityStatus.available
            : MicrophoneAvailabilityStatus.permissionDenied;
      }

      if (isClosed) return false;

      if (status == MicrophoneAvailabilityStatus.available) {
        isMicrophoneAvailable.value = true;
        _stopMicAvailabilityWatch();
        sttService?.clearMicrophoneUnavailableError();
        return true;
      }

      isMicrophoneAvailable.value = false;
      _startMicAvailabilityWatch();
      if (showDisabledSnackbar) {
        AppSnackbar.show(SttConstants.microphoneDisabledMessage);
      }
      return false;
    } catch (e) {
      debugPrint('[InterviewSessionController] Mic availability note: $e');
      return isMicrophoneAvailable.value;
    } finally {
      _isRecheckingMic = false;
    }
  }

  void _startMicAvailabilityWatch() {
    if (_micRecheckTimer != null || isClosed || _isTestEnv) return;
    _micRecheckTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => unawaited(_recheckMicrophoneSilently()),
    );
  }

  void _stopMicAvailabilityWatch() {
    _micRecheckTimer?.cancel();
    _micRecheckTimer = null;
  }

  Future<void> _recheckMicrophoneSilently() async {
    if (isClosed ||
        isEndingSession.value ||
        sessionEndTime.value != null ||
        _isRecheckingMic) {
      return;
    }
    await checkMicrophoneAvailability(showDisabledSnackbar: false);
  }

  /// Rechecks microphone availability shortly after a hardware mute key press
  /// (F4 / Fn + F4 / mic mute key) so Windows finishes updating endpoint state.
  void onMicrophoneHardwareKeyPressed() {
    if (isClosed || _isTestEnv) return;
    _micKeyRecheckTimer?.cancel();
    _micKeyRecheckTimer = Timer(
      const Duration(milliseconds: 250),
      () => unawaited(checkMicrophoneAvailability(showDisabledSnackbar: false)),
    );
  }

  /// Rechecks microphone availability when the app window regains focus.
  void onAppResumed() {
    if (isClosed || _isTestEnv) return;
    unawaited(checkMicrophoneAvailability(showDisabledSnackbar: false));
  }

  /// Start recording voice input with the selected offline Whisper model
  Future<void> startListening() async {
    if (isListening.value ||
        (stt?.sttState.value.isBusy ?? false) ||
        isAiGenerating.value ||
        isTranscribing.value ||
        isPaused.value ||
        isEndingSession.value ||
        sessionEndTime.value != null) {
      return;
    }
    _cancelPendingMicStart = false;
    transientMicHint.value = null;
    final startGen = ++_micSessionGeneration;
    stt?.cancelActiveTranscription();

    await _stopTtsAndSettle();

    if (_cancelPendingMicStart ||
        startGen != _micSessionGeneration ||
        isClosed ||
        isPaused.value ||
        isAiGenerating.value ||
        isEndingSession.value ||
        sessionEndTime.value != null) {
      isListening.value = false;
      return;
    }

    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      isListening.value = true;
      return;
    }

    final sttService =
        stt ?? Get.put<WhisperSttService>(WhisperSttService(), permanent: true);
    _bindSttCallbacks();

    if (!kIsWeb && Platform.isWindows) {
      final isAvailable = await checkMicrophoneAvailability(
        showDisabledSnackbar: true,
      );
      if (_cancelPendingMicStart ||
          startGen != _micSessionGeneration ||
          isClosed) {
        isListening.value = false;
        return;
      }
      if (!isAvailable) {
        isListening.value = false;
        return;
      }
    } else {
      try {
        final status = await Permission.microphone.request();
        if (_cancelPendingMicStart ||
            startGen != _micSessionGeneration ||
            isClosed) {
          isListening.value = false;
          return;
        }
        if (status.isDenied || status.isPermanentlyDenied) {
          isListening.value = false;
          AppSnackbar.show(
            'Please grant microphone permission in system settings to use voice input.',
          );
          return;
        }
      } catch (e) {
        debugPrint('[InterviewSessionController] Permission check note: $e');
      }
    }

    if (!sttService.isModelReady.value) {
      final isReady = await sttService.checkModelStatus();
      if (_cancelPendingMicStart ||
          startGen != _micSessionGeneration ||
          isClosed) {
        isListening.value = false;
        return;
      }
      if (!isReady) {
        isListening.value = false;
        _showModelDownloadDialog();
        return;
      }
    }

    final started = await sttService.startRecording(
      autoEndOnSilence: isAutoMicMode,
    );
    if (_cancelPendingMicStart ||
        startGen != _micSessionGeneration ||
        isClosed ||
        isPaused.value ||
        isAiGenerating.value ||
        isEndingSession.value) {
      isListening.value = false;
      if (started) {
        unawaited(sttService.cancelRecording());
      }
      return;
    }

    if (started) {
      isMicrophoneAvailable.value = true;
      _stopMicAvailabilityWatch();
      isListening.value = true;
    } else {
      isListening.value = false;
      final error =
          sttService.errorMessage.value ?? 'Could not start microphone.';
      if (error == SttConstants.microphoneDisabledMessage) {
        isMicrophoneAvailable.value = false;
        _startMicAvailabilityWatch();
      }
      AppSnackbar.show(error);
    }
  }

  /// Stop recording and run the 3-gate STT pipeline (VAD -> Whisper -> Validator)
  Future<void> stopListeningAndTranscribe() async {
    final stopGen = ++_micSessionGeneration;
    isListening.value = false;
    transientMicHint.value = null;

    final sttService = stt;
    if (sttService == null) {
      isTranscribing.value = false;
      return;
    }

    isTranscribing.value = true;
    String? transcribedText;
    try {
      transcribedText = await sttService.stopAndTranscribeForSession(
        expectLatinScript: _shouldExpectLatinScript,
      );
    } finally {
      // Ensure transcribing indicator / live bubble clears unconditionally so
      // rejected or empty speech returns quietly to "Microphone ready".
      isTranscribing.value = false;
    }

    if (stopGen != _micSessionGeneration ||
        isClosed ||
        isEndingSession.value ||
        sessionEndTime.value != null) {
      return;
    }

    await handleVoiceTranscription(
      transcribedText,
      sttError: sttService.errorMessage.value,
      hasSttErrorState: sttService.sttState.value == SttState.error,
    );
  }

  /// Routes validated voice transcripts to [submitUserMessage].
  /// Silent, short, or hallucinated recordings are discarded quietly without
  /// adding bubbles, triggering AI, saving to SQLite, or speaking an error.
  Future<void> handleVoiceTranscription(
    String? rawTranscribedText, {
    String? sttError,
    bool hasSttErrorState = false,
  }) async {
    if (isClosed ||
        _isTextInputDisposed ||
        isEndingSession.value ||
        sessionEndTime.value != null) {
      return;
    }

    if (hasSttErrorState && sttError != null && sttError.isNotEmpty) {
      debugPrint('[InterviewSessionController] STT error: $sttError');
      if (!_isTestEnv) {
        AppSnackbar.show(sttError);
      }
      return;
    }

    if (rawTranscribedText == null || rawTranscribedText.trim().isEmpty) {
      isListening.value = false;
      isTranscribing.value = false;
      return;
    }

    await submitUserMessage(rawTranscribedText, fromStt: true);
  }

  /// Legacy entrypoint retained for views/tests; delegates through Gate 3 [submitUserMessage].
  Future<void> sendUserMessage(String text) =>
      submitUserMessage(text, fromStt: false);

  /// Gate 3 unified submission path for both STT and typed input:
  /// validates via [TranscriptValidator], deduplicates rapid retries,
  /// and sends only verified user speech/text to the AI.
  Future<void> submitUserMessage(
    String text, {
    bool fromStt = false,
  }) async {
    if (isClosed ||
        _isTextInputDisposed ||
        isEndingSession.value ||
        sessionEndTime.value != null ||
        isAiGenerating.value) {
      return;
    }

    final validation = TranscriptValidator.validate(
      text,
      vadMetrics: fromStt ? stt?.lastVadMetrics : null,
      isTypedInput: !fromStt,
      expectLatinScript: _shouldExpectLatinScript,
    );

    if (!validation.isValid) {
      debugPrint(
        '[InterviewSessionController] Gate 3 rejected input (${validation.rejectionReason})',
      );
      return;
    }

    final sanitizedInput = validation.cleanedText;
    final normalizedKey = sanitizedInput.toLowerCase();
    final submitNow = DateTime.now();
    if (_lastSubmittedNormalizedText == normalizedKey &&
        _lastSubmittedAt != null &&
        submitNow.difference(_lastSubmittedAt!) < const Duration(seconds: 3)) {
      debugPrint(
        '[InterviewSessionController] Ignored duplicate rapid user submission.',
      );
      return;
    }
    _lastSubmittedNormalizedText = normalizedKey;
    _lastSubmittedAt = submitNow;
    transientMicHint.value = null;

    if (isListening.value) {
      isListening.value = false;
      if (!_isTestEnv && stt != null && stt!.sttState.value.isRecording) {
        unawaited(stt!.cancelRecording());
      }
    }
    if (!fromStt && !_isTextInputDisposed) {
      textInputController.clear();
    }
    stopSpeech();

    final now = DateTime.now();
    final timeStr = DateTimeUtils.formatTime(now);

    final userMessage = TranscriptMessage(
      id: 'user_${now.millisecondsSinceEpoch}',
      isAi: false,
      senderName: 'You',
      text: sanitizedInput,
      timestamp: timeStr,
    );
    transcriptMessages.add(userMessage);

    // Handle repeat / clarification requests locally without calling the AI
    final previousQuestion = latestAiQuestion;
    if (PromptTemplates.isRepeatRequest(sanitizedInput) &&
        previousQuestion.isNotEmpty) {
      final simplified = TextSanitizer.sanitize(
        PromptTemplates.buildSimplifiedRepeatReply(
          previousQuestion,
          userInput: sanitizedInput,
        ),
        enforceSentenceLimit: true,
        stripOpener: false,
      );
      if (simplified.isNotEmpty) {
        final repeatMsg = TranscriptMessage(
          id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
          isAi: true,
          senderName: 'DuTalk AI',
          text: simplified,
          timestamp: DateTimeUtils.formatTime(DateTime.now()),
        );
        transcriptMessages.add(repeatMsg);
        currentQuestionText.value = simplified;
        _agent?.commitAssistantReply(
          simplified,
          interrupted: false,
          messageId: repeatMsg.id,
          timestamp: repeatMsg.timestamp,
        );
        playAiResponse(
          simplified,
          utteranceId: repeatMsg.id,
          notifyOnComplete: true,
        );
        return;
      }
    }

    _cancelActiveAiTurn();
    isAiGenerating.value = true;
    questionErrorMessage.value = '';
    currentQuestionText.value = '';

    final historyBeforeTurn = transcriptMessages.sublist(
      0,
      transcriptMessages.length - 1,
    );
    final aiMsgId = 'ai_${DateTime.now().millisecondsSinceEpoch}';
    final turnEpoch = ++_turnEpoch;

    try {
      final aiService = ai;
      if (aiService == null || !aiService.isConfigured) {
        final provider = aiService?.activeProvider.value;
        throw AiException(
          provider == AiProvider.openRouter
              ? 'OpenRouter API key is missing. Please enter your API key in Settings.'
              : (aiService != null &&
                      provider == AiProvider.ollama &&
                      aiService.ollamaModel.value.trim().isEmpty
                  ? 'No Ollama model is selected. Open Settings, refresh installed models, and select an available model.'
                  : 'AI service is not configured. Configure an AI provider in Settings.'),
          provider: provider,
        );
      }

      final sessionCtrl = Get.isRegistered<SessionController>()
          ? Get.find<SessionController>()
          : null;
      final candidateName = Get.isRegistered<ProfileController>()
          ? Get.find<ProfileController>().fullName
          : null;

      final agent = _ensureAgent(
        sessionCtrl: sessionCtrl,
        candidateName: candidateName,
      );

      final Stream<String> stream = agent != null
          ? agent.reply(
              sanitizedInput,
              messageId: userMessage.id,
              timestamp: userMessage.timestamp,
            )
          : aiService.streamSessionReply(
              userInput: sanitizedInput,
              transcriptHistory: historyBeforeTurn,
              sessionController: sessionCtrl,
              totalTarget: totalQuestions.value,
            );

      await _streamAiTurn(
        stream: stream,
        aiMsgId: aiMsgId,
        turnEpoch: turnEpoch,
        isInitialTurn: false,
        failedUserInput: sanitizedInput,
        onPlaceholderRetry: (raw) async {
          if (agent != null) {
            return agent.retryWithoutPlaceholders(
              rawReply: raw,
              userInput: sanitizedInput,
            );
          }
          return aiService.retryReplyWithoutPlaceholders(
            rawReply: raw,
            userInput: sanitizedInput,
            transcriptHistory: historyBeforeTurn,
            sessionController: sessionCtrl,
            totalTarget: totalQuestions.value,
          );
        },
      );
    } catch (e) {
      if (turnEpoch != _turnEpoch || isClosed) return;
      debugPrint('[InterviewSessionController] Error generating AI turn: $e');
      isAiGenerating.value = false;
      _lastFailedUserMessage = sanitizedInput;
      _lastSubmittedNormalizedText = null;
      _lastSubmittedAt = null;
      final errorText = e is AiException
          ? e.message
          : (e is AiClientException
              ? e.message
              : e.toString().replaceFirst('Exception: ', '').trim());
      questionErrorMessage.value = errorText.isNotEmpty
          ? errorText
          : 'Failed to generate AI response. Please retry.';
    }
  }

  void playAiResponse(
    String text, {
    String? utteranceId,
    bool notifyOnComplete = false,
  }) {
    if (isEndingSession.value || sessionEndTime.value != null || isClosed) {
      return;
    }
    if (Get.isRegistered<TtsService>()) {
      if (utteranceId != null) {
        currentQuestionUtteranceId.value = utteranceId;
      }
      TtsService.to.speak(
        text,
        displayText: text,
        utteranceId: utteranceId,
        notifyOnComplete: notifyOnComplete,
      );
    }
  }

  void stopSpeech() {
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
  }

  String get formattedStartTime =>
      DateTimeUtils.formatTime(sessionStartTime.value);

  String get formattedElapsedTimer =>
      DateTimeUtils.formatDigitalClock(elapsedDuration.value);

  String get formattedDurationReadable =>
      DateTimeUtils.formatDurationReadable(elapsedDuration.value);

  void cancelSession({SidebarTab? navigateToTab}) {
    if (isEndingSession.value) return;
    _micSessionGeneration++;
    _cancelPendingMicStart = true;
    _cancelActiveAiTurn();
    if (_agent != null) {
      unawaited(_agent!.close());
      _agent = null;
    }
    stopSpeech();
    unawaited(stt?.cancelRecording() ?? Future<void>.value());
    stt?.cancelActiveTranscription();
    isAiGenerating.value = false;
    _timer?.cancel();
    isListening.value = false;
    isTranscribing.value = false;
    if (navigateToTab != null) {
      if (Get.isRegistered<HomeController>()) {
        HomeController.to.selectedTab.value = navigateToTab;
        if (navigateToTab != SidebarTab.sessions) {
          HomeController.to.activeChatId.value = null;
        }
      }
      if (Get.key.currentState != null) {
        if (Get.currentRoute == AppRoutes.interviewSession) {
          Get.until(
                (route) => route.settings.name == AppRoutes.home || route.isFirst,
          );
        } else if (Get.key.currentState!.canPop()) {
          Get.back();
        }
      }
      return;
    }
    if (Get.key.currentState != null) {
      if (Get.key.currentState!.canPop()) {
        Get.back();
        return;
      }
      if (Get.isRegistered<HomeController>()) {
        HomeController.to.changeTab(SidebarTab.sessions);
      }
      Get.offAllNamed(AppRoutes.home);
    }
  }

  int get userMessageCount => transcriptMessages
      .where((m) => !m.isAi && m.text.trim().isNotEmpty)
      .length;

  bool get canEndSessionForFeedback =>
      userMessageCount >= minUserMessagesForFeedback;

  String get minMessagesRequirementMessage {
    final remaining = minUserMessagesForFeedback - userMessageCount;
    return 'Send at least $minUserMessagesForFeedback messages to end the session and generate feedback ($userMessageCount/$minUserMessagesForFeedback sent, $remaining more needed).';
  }

  Future<void> endSession() async {
    if (isEndingSession.value) return;
    if (!canEndSessionForFeedback) {
      if (!_isTestEnv) {
        AppSnackbar.show(minMessagesRequirementMessage);
      }
      return;
    }
    isEndingSession.value = true;
    _micSessionGeneration++;
    _cancelPendingMicStart = true;
    _cancelActiveAiTurn();

    stopSpeech();
    unawaited(stt?.cancelRecording() ?? Future<void>.value());
    stt?.cancelActiveTranscription();
    isAiGenerating.value = false;
    _timer?.cancel();
    isListening.value = false;
    isTranscribing.value = false;
    final now = DateTime.now();
    sessionEndTime.value = now;

    final progressController = AppProgressDialogController(
      title: 'Analyzing your session...',
      message: 'Extracting conversation transcript and language patterns...',
      progress: 0.25,
      currentStageIndex: 0,
      stages: const [
        'Analyzing session',
        'Generating AI Feedback',
        'Saving session data',
      ],
    );

    if (Get.overlayContext != null || Get.context != null) {
      Get.dialog(
        AppProgressDialog(controller: progressController),
        barrierDismissible: false,
      );
    }

    try {
      progressController.updateStage(
        title: 'Generating AI Feedback...',
        message: 'Evaluating answer quality, fluency, and technical depth...',
        progress: 0.55,
        stageIndex: 1,
      );

      final sessionCtrl = Get.isRegistered<SessionController>()
          ? Get.find<SessionController>()
          : null;

      final isEnglish =
          sessionCtrl?.selectedModule.value ==
              PracticeModule.englishConversation;

      final title = isEnglish
          ? (sessionCtrl?.selectedTopic.value ?? 'Daily English Practice')
          : '${sessionCtrl?.targetJobRole.value ?? "Software Engineer"} Mock';

      final module = isEnglish
          ? PracticeModule.englishConversation
          : PracticeModule.mockInterview;

      SessionEvaluationResult? evaluation;
      if (ai != null && ai!.isConfigured) {
        try {
          if (_agent != null && !_useCustomAiServiceOverride) {
            if (_agent is InterviewAgent) {
              evaluation = await (_agent as InterviewAgent)
                  .generateFeedbackReport(
                sessionDuration: elapsedDuration.value,
                transcriptOverride: transcriptMessages.toList(),
              );
            } else if (_agent is EnglishPartnerAgent) {
              evaluation = await (_agent as EnglishPartnerAgent)
                  .generateFeedbackReport(
                sessionDuration: elapsedDuration.value,
                transcriptOverride: transcriptMessages.toList(),
              );
            } else {
              evaluation = await _agent!.generateFeedbackReport(
                sessionDuration: elapsedDuration.value,
              );
            }
          } else {
            evaluation = await ai!.generateSessionEvaluation(
              transcriptHistory: transcriptMessages,
              module: module,
              role: sessionCtrl?.targetJobRole.value,
              topic: sessionCtrl?.selectedTopic.value,
              difficulty: isEnglish
                  ? (sessionCtrl?.englishDifficulty.value ??
                      DifficultyLevel.intermediate)
                  : (sessionCtrl?.mockDifficulty.value ??
                      DifficultyLevel.intermediate),
              interviewType: sessionCtrl?.selectedInterviewType.value,
              technicalSkills:
                  sessionCtrl?.selectedTechnicalSkills.toList() ?? const [],
              softSkills: sessionCtrl?.selectedSoftSkills.toList() ?? const [],
              targetCompany: sessionCtrl?.targetCompanyController.text.trim(),
              education: sessionCtrl?.selectedEducation.value,
              sessionDuration: elapsedDuration.value,
            );
          }
        } catch (e) {
          debugPrint('[InterviewSessionController] AI evaluation error: $e');
        }
      }

      // Reset agent memory once session report has been generated
      if (_agent != null) {
        unawaited(_agent!.close());
        _agent = null;
      }

      // Deterministic local NLP fallback only if AI evaluation was unavailable or failed
      evaluation ??= TranscriptEvaluator.evaluate(
        transcriptHistory: transcriptMessages,
        module: module,
        role: sessionCtrl?.targetJobRole.value,
        topic: sessionCtrl?.selectedTopic.value,
        difficulty: isEnglish
            ? (sessionCtrl?.englishDifficulty.value ??
                DifficultyLevel.intermediate)
            : (sessionCtrl?.mockDifficulty.value ??
                DifficultyLevel.intermediate),
        interviewType: sessionCtrl?.selectedInterviewType.value,
        technicalSkills:
            sessionCtrl?.selectedTechnicalSkills.toList() ?? const [],
        softSkills: sessionCtrl?.selectedSoftSkills.toList() ?? const [],
        targetCompany: sessionCtrl?.targetCompanyController.text.trim(),
        education: sessionCtrl?.selectedEducation.value,
      );

      progressController.updateStage(
        title: 'Saving session data...',
        message: 'Writing session metrics, scores, and history to database...',
        progress: 0.88,
        stageIndex: 2,
      );

      if (activeSessionId.trim().isEmpty) {
        activeSessionId = 'chat_${now.millisecondsSinceEpoch}';
      }

      final sessionItem = ChatSessionItem(
        id: activeSessionId,
        title: title,
        module: module,
        updatedAt: now,
        startTime: sessionStartTime.value,
        endTime: now,
        score: evaluation.overallScore,
        messageCount: transcriptMessages.length,
        summary: evaluation.summary,
        strengths: evaluation.keyStrengths,
        areasToImprove: evaluation.areasToImprove,
      );

      if (Get.isRegistered<HomeController>()) {
        HomeController.to.addChatSession(sessionItem, persistToDb: false);
      }
      if (Get.isRegistered<ProfileController>()) {
        ProfileController.to.onSessionCompleted(sessionItem);
      }
      if (Get.isRegistered<ProgressController>()) {
        ProgressController.to.onSessionCompleted(sessionItem);
      }

      await _persistCompleteSession(sessionItem, evaluation);

      progressController.complete(
        title: 'Feedback Ready!',
        message: 'Opening your detailed review...',
      );

      if (Get.isDialogOpen == true) {
        Get.back();
      }

      final navigationArgs = <String, dynamic>{
        'startTime': sessionStartTime.value,
        'endTime': now,
        'duration': elapsedDuration.value,
        'session': sessionItem,
        'evaluation': evaluation,
        'module': module,
        'canContinueSession': true,
      };

      stopSpeech();
      Get.toNamed(AppRoutes.reviewFeedback, arguments: navigationArgs);
    } catch (e, stack) {
      debugPrint(
        '[InterviewSessionController] Error in endSession: $e\n$stack',
      );
      if (Get.isDialogOpen == true) {
        Get.back();
      }
      AppSnackbar.show('Could not complete evaluation: $e');
    } finally {
      isEndingSession.value = false;
    }
  }

  List<TranscriptMessage> _buildSanitizedTranscriptsForPersistence() {
    return transcriptMessages.map((msg) {
      final sanitizedText = msg.isAi
          ? TextSanitizer.sanitize(msg.text, enforceSentenceLimit: false)
          : TextSanitizer.sanitizeUserInput(msg.text);
      return TranscriptMessage(
        id: msg.id,
        isAi: msg.isAi,
        senderName: msg.senderName,
        text: sanitizedText.isNotEmpty ? sanitizedText : msg.text.trim(),
        timestamp: msg.timestamp,
      );
    }).toList();
  }

  Future<void> _persistCompleteSession(
      ChatSessionItem session,
      SessionEvaluationResult evaluation,
      ) async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) {
      return;
    }
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final sanitizedMessages = _buildSanitizedTranscriptsForPersistence();
      final metricItems = evaluation.metrics
          .map(
            (m) => SessionMetricItem(
          sessionId: session.id,
          title: m.title,
          score: m.score,
          iconCodePoint: m.icon.codePoint,
          status: m.status,
        ),
      )
          .toList();

      if (Get.isRegistered<AppDatabaseService>()) {
        await AppDatabaseService.to.saveCompleteSession(
          session: session,
          messages: sanitizedMessages,
          metrics: metricItems,
        );
      } else {
        await AppDatabase.instance.chatSessionDao.insertSession(session);
        await _persistTranscripts(session.id);
        await AppDatabase.instance.sessionMetricsDao.saveMetrics(
          session.id,
          metricItems,
        );
      }
    } catch (e) {
      debugPrint(
        '[InterviewSessionController] Error persisting complete session: $e',
      );
    }
  }

  Future<void> _persistTranscripts(String sessionId) async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) {
      return;
    }
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.transcriptMessageDao
          .deleteMessagesBySessionId(sessionId);
      await AppDatabase.instance.transcriptMessageDao.insertMessages(
        sessionId,
        _buildSanitizedTranscriptsForPersistence(),
      );
    } catch (e) {
      debugPrint(
        '[InterviewSessionController] Note saving transcripts to SQLite: $e',
      );
    }
  }

  @override
  void onClose() {
    _micSessionGeneration++;
    _cancelPendingMicStart = true;
    _cancelActiveAiTurn();
    if (_agent != null) {
      unawaited(_agent!.close());
      _agent = null;
    }
    if (Get.isRegistered<TtsService>()) {
      final tts = TtsService.to;
      tts.onBeforeSpeak = null;
      tts.onTurnSpeechCompleted = null;
    }
    if (stt != null) {
      stt!.onSilenceAutoStop = null;
      stt!.onSpeechEndDetected = null;
      stt!.cancelActiveTranscription();
      unawaited(stt!.cancelRecording());
    }
    stopSpeech();
    _timer?.cancel();
    _modeFeedbackTimer?.cancel();
    _stopMicAvailabilityWatch();
    _micKeyRecheckTimer?.cancel();
    if (!_isTextInputDisposed) {
      _isTextInputDisposed = true;
      textInputController.dispose();
      textInputFocusNode.dispose();
    }
    super.onClose();
  }
}
