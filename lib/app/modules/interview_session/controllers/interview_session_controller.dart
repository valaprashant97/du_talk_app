import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_progress_dialog.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/app_database_service.dart';
import '../../../data/database/daos/session_metrics_dao.dart';
import '../../../data/models/chat_session_item.dart';
import '../../../data/models/session_tracking_models.dart';
import '../../../data/models/transcript_message.dart';
import '../../../routes/app_routes.dart';
import '../../home/controllers/home_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../progress/controllers/progress_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../../services/ai_service.dart';
import '../../../services/ollama_prompt_builder.dart';
import '../../../services/transcript_evaluator.dart';
import '../../../services/tts_service.dart';
import '../../../services/whisper_stt_service.dart';

class InterviewSessionController extends GetxController {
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
  final RxString questionErrorMessage = ''.obs;
  String? _lastFailedUserMessage;
  final RxInt questionNumber = 1.obs;
  final RxInt totalQuestions = 8.obs;
  final RxString interviewerRole = 'Mock Interview'.obs;
  final TextEditingController textInputController = TextEditingController();
  bool _isTextInputDisposed = false;

  String get latestAiQuestion {
    for (int i = transcriptMessages.length - 1; i >= 0; i--) {
      if (transcriptMessages[i].isAi) {
        return transcriptMessages[i].text;
      }
    }
    return '';
  }

  // Stt Service accessor
  WhisperSttService? get stt =>
      Get.isRegistered<WhisperSttService>() ? WhisperSttService.to : null;

  AiService? get ai => Get.isRegistered<AiService>() ? AiService.to : null;
  final RxBool isAiGenerating = false.obs;

  // --- Live Persistence & Response Timing State ---
  String _activeSessionId = '';
  String? _currentQuestionId;
  int _persistedQuestionSeq = 0;
  DateTime? _lastTtsEndedAt;
  DateTime? _ttsInterruptedAt;
  DateTime? _questionPresentedAt;
  Worker? _ttsCompletionWorker;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  bool get _canPersistToDb => !_isTestEnv || AppDatabase.instance.isInitialized;

  @override
  void onInit() {
    super.onInit();
    _syncLanguageWithSessionSettings();
    _bindTtsCompletionTracker();

    final args = Get.arguments;
    if (args is Map && args['isNewSession'] == true) {
      initNewSession();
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

  void _bindTtsCompletionTracker() {
    if (Get.isRegistered<TtsService>()) {
      _ttsCompletionWorker = ever<DateTime?>(
        TtsService.to.lastPlaybackCompletedAt,
        (completedAt) {
          if (completedAt != null) {
            _lastTtsEndedAt = completedAt;
          }
        },
      );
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
    questionErrorMessage.value = '';
    _persistedQuestionSeq = 0;
    _currentQuestionId = null;
    _lastTtsEndedAt = null;
    _ttsInterruptedAt = null;
    _questionPresentedAt = null;
    startSession();

    _activeSessionId = 'chat_${sessionStartTime.value.millisecondsSinceEpoch}';
    await _persistActiveSessionStart();

    await _generateInitialQuestion();
  }

  Future<void> _generateInitialQuestion() async {
    final sessionCtrl = Get.isRegistered<SessionController>()
        ? Get.find<SessionController>()
        : null;
    final isEnglish =
        sessionCtrl?.selectedModule.value == PracticeModule.englishConversation;

    isAiGenerating.value = true;
    questionErrorMessage.value = '';
    _lastTtsEndedAt = null;
    _ttsInterruptedAt = null;

    try {
      final aiService = ai;
      if (aiService == null || !aiService.isConfigured) {
        throw StateError('AI service is not configured. Configure an AI provider in Settings.');
      }

      final utteranceId = 'ai_${DateTime.now().millisecondsSinceEpoch}';
      final streamedBuffer = StringBuffer();

      final openingQuestion = await aiService.generateInitialQuestion(
        module: sessionCtrl?.selectedModule.value ?? PracticeModule.mockInterview,
        role: sessionCtrl?.targetJobRole.value,
        topic: sessionCtrl != null &&
                sessionCtrl.isCustomTopic &&
                sessionCtrl.customTopicController.text.trim().isNotEmpty
            ? sessionCtrl.customTopicController.text.trim()
            : sessionCtrl?.selectedTopic.value,
        difficulty: isEnglish
            ? (sessionCtrl?.englishDifficulty.value ?? DifficultyLevel.intermediate)
            : (sessionCtrl?.mockDifficulty.value ?? DifficultyLevel.intermediate),
        interviewType: sessionCtrl?.selectedInterviewType.value,
        technicalSkills: sessionCtrl?.selectedTechnicalSkills.toList() ?? const [],
        softSkills: sessionCtrl?.selectedSoftSkills.toList() ?? const [],
        targetCompany: sessionCtrl?.targetCompanyController.text.trim(),
        education: sessionCtrl?.selectedEducation.value,
        personality: sessionCtrl?.selectedPersonality.value.label,
        dialect: sessionCtrl?.selectedDialect.value.label,
        conversationStyle: sessionCtrl?.selectedConversationStyle.value.label,
        correctionMode: sessionCtrl?.selectedCorrectionMode.value.label,
        responseStyle: sessionCtrl?.selectedResponseStyle.value.label,
        onSentence: (sentence) {
          if (streamedBuffer.isNotEmpty) streamedBuffer.write(' ');
          streamedBuffer.write(sentence);
          currentQuestionText.value =
              OllamaPromptBuilder.sanitizeModelReply(streamedBuffer.toString());
          enqueueAiSentence(sentence, utteranceId: utteranceId);
        },
      );

      final sanitizedOpening =
          OllamaPromptBuilder.sanitizeModelReply(openingQuestion);
      if (sanitizedOpening.trim().isEmpty) {
        throw Exception('Received empty question from AI.');
      }

      currentQuestionText.value = sanitizedOpening;
      _questionPresentedAt = DateTime.now();
      final initialMsg = TranscriptMessage(
        id: utteranceId,
        isAi: true,
        senderName: 'DuTalk AI',
        text: sanitizedOpening,
        timestamp: DateTimeUtils.formatTime(_questionPresentedAt),
      );
      transcriptMessages.add(initialMsg);
      await _persistAiTurn(initialMsg);
    } catch (e) {
      debugPrint('[InterviewSessionController] Note generating initial question: $e');
      questionErrorMessage.value =
      'Could not generate initial question. Please check your connection and retry.';
    } finally {
      isAiGenerating.value = false;
    }
  }

  Future<void> retryQuestion() async {
    questionErrorMessage.value = '';
    if (transcriptMessages.isEmpty || currentQuestionText.value.isEmpty) {
      await _generateInitialQuestion();
    } else if (_lastFailedUserMessage != null &&
        _lastFailedUserMessage!.isNotEmpty) {
      final retryMsg = _lastFailedUserMessage!;
      _lastFailedUserMessage = null;
      await sendUserMessage(retryMsg);
    } else {
      await _generateInitialQuestion();
    }
  }

  Future<void> _loadTranscriptsFromDbIfAvailable() async {
    final args = Get.arguments;
    String? sessionId;
    if (args is Map && args['sessionId'] != null) {
      sessionId = args['sessionId'] as String;
    } else if (args is ChatSessionItem) {
      sessionId = args.id;
    } else if (Get.isRegistered<HomeController>() &&
        HomeController.to.activeChatId.value != null) {
      sessionId = HomeController.to.activeChatId.value;
    }
    if (sessionId == null) return;

    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final loaded = await AppDatabase.instance.transcriptMessageDao
          .getMessagesBySessionId(sessionId);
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

  void _syncLanguageWithSessionSettings() {
    // Default to automatic language detection so the spoken language
    // (Hindi, English, or Gujarati) is detected without manual selection.
    stt?.setLanguage(WhisperLanguage.auto);
  }

  void startSession() {
    sessionStartTime.value = DateTime.now();
    sessionEndTime.value = null;
    elapsedDuration.value = Duration.zero;
    isPaused.value = false;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isPaused.value) {
        elapsedDuration.value += const Duration(seconds: 1);
      }
    });
  }

  void pauseSession() {
    if (isPaused.value) return;
    isPaused.value = true;
    _timer?.cancel();
    stopSpeech();
    if (stt != null && stt!.sttState.value.isRecording) {
      stt!.cancelRecording();
      isListening.value = false;
    }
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

  /// Toggle microphone recording and trigger offline Whisper Base transcription
  Future<void> toggleListening([bool? listening]) async {
    final target = listening ?? !isListening.value;
    isListening.value = target;
    if (target) {
      stopSpeech();
    }
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    if (target) {
      await startListening();
    } else {
      await stopListeningAndTranscribe();
    }
  }

  /// Start recording voice input with Whisper Base STT
  Future<void> startListening() async {
    stopSpeech();

    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      isListening.value = true;
      return;
    }

    if (stt == null) {
      isListening.value = false;
      Get.snackbar(
        'Speech Recognition Unavailable',
        'Whisper STT Service is not initialized.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.black87,
        colorText: Colors.white,
      );
      return;
    }

    try {
      final status = await Permission.microphone.request();
      if (status.isDenied || status.isPermanentlyDenied) {
        isListening.value = false;
        Get.snackbar(
          'Microphone Permission Required',
          'Please grant microphone permission in system settings to use voice input.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.black87,
          colorText: Colors.white,
        );
        return;
      }
    } catch (e) {
      debugPrint('[InterviewSessionController] Permission check note: $e');
    }

    // Check if the offline model is loaded
    if (!stt!.isModelReady.value) {
      final isReady = await stt!.checkModelStatus();
      if (!isReady) {
        isListening.value = false;
        _showModelDownloadDialog();
        return;
      }
    }

    final started = await stt!.startRecording();
    if (started) {
      isListening.value = true;
    } else {
      isListening.value = false;
      final error = stt!.errorMessage.value ?? 'Could not start microphone.';
      Get.snackbar(
        'Microphone Error',
        error,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.black87,
        colorText: Colors.white,
      );
    }
  }

  /// Stop recording and transcribe offline with Whisper Base
  Future<void> stopListeningAndTranscribe() async {
    isListening.value = false;

    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }

    if (stt == null) return;

    isTranscribing.value = true;
    final transcribedText = await stt!.stopAndTranscribe();
    final responseCompletedAt = DateTime.now();
    isTranscribing.value = false;

    if (transcribedText != null && transcribedText.trim().isNotEmpty) {
      await sendUserMessage(
        transcribedText,
        responseCompletedAt: responseCompletedAt,
      );
    } else {
      final error = stt!.errorMessage.value;
      if (error != null && error.isNotEmpty) {
        Get.snackbar(
          'Transcription Notice',
          error,
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  /// Submits a user message (from voice or text input) and triggers AI response
  Future<void> sendUserMessage(
    String text, {
    DateTime? responseCompletedAt,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || isAiGenerating.value) return;

    if (!_isTextInputDisposed) {
      textInputController.clear();
    }
    stopSpeech();

    final now = responseCompletedAt ?? DateTime.now();
    final responseTimeSeconds = _calculateResponseTimeSeconds(now);
    final timeStr = DateTimeUtils.formatTime(now);

    final userMessage = TranscriptMessage(
      id: 'user_${now.millisecondsSinceEpoch}',
      isAi: false,
      senderName: 'You',
      text: trimmed,
      timestamp: timeStr,
    );
    transcriptMessages.add(userMessage);
    await _persistUserTurn(
      userMessage,
      responseTimeSeconds: responseTimeSeconds,
      answeredAt: now,
    );

    isAiGenerating.value = true;
    questionErrorMessage.value = '';
    _lastTtsEndedAt = null;
    _ttsInterruptedAt = null;

    try {
      final aiMsgId = 'ai_${DateTime.now().millisecondsSinceEpoch}';
      final streamedBuffer = StringBuffer();

      final aiReplyText = await _generateAiResponseWithFallback(
        trimmed,
        onResetStream: () {
          streamedBuffer.clear();
          stopSpeech();
        },
        onSentence: (sentence) {
          if (streamedBuffer.isNotEmpty) streamedBuffer.write(' ');
          streamedBuffer.write(sentence);
          currentQuestionText.value =
              OllamaPromptBuilder.sanitizeModelReply(streamedBuffer.toString());
          enqueueAiSentence(sentence, utteranceId: aiMsgId);
        },
      );
      final sanitizedReply = OllamaPromptBuilder.sanitizeModelReply(aiReplyText);
      if (sanitizedReply.trim().isEmpty) {
        throw Exception('AI returned empty response.');
      }
      _questionPresentedAt = DateTime.now();
      final aiMessage = TranscriptMessage(
        id: aiMsgId,
        isAi: true,
        senderName: 'DuTalk AI',
        text: sanitizedReply,
        timestamp: DateTimeUtils.formatTime(_questionPresentedAt),
      );
      transcriptMessages.add(aiMessage);
      currentQuestionText.value = sanitizedReply;
      questionNumber.value = math.min(
        totalQuestions.value,
        questionNumber.value + 1,
      );
      await _persistAiTurn(aiMessage);
    } catch (e) {
      debugPrint('[InterviewSessionController] Error generating AI question: $e');
      _lastFailedUserMessage = trimmed;
      questionErrorMessage.value =
      'Failed to generate response. Please check your connection and retry.';
    } finally {
      isAiGenerating.value = false;
    }
  }

  double _calculateResponseTimeSeconds(DateTime userCompletedAt) {
    final anchor = _lastTtsEndedAt ?? _ttsInterruptedAt ?? _questionPresentedAt;
    if (anchor == null) return 0.0;
    final diffMs = userCompletedAt.difference(anchor).inMilliseconds;
    if (diffMs <= 0) return 0.0;
    return double.parse((diffMs / 1000.0).toStringAsFixed(2));
  }

  void setSttLanguage(WhisperLanguage language) {
    stt?.setLanguage(language);
  }

  void downloadModel() {
    _showModelDownloadDialog();
  }

  /// Shows offline model download dialog if ggml-base.bin is missing
  void _showModelDownloadDialog() {
    Get.dialog(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.download_for_offline_rounded, color: Colors.blueAccent),
            SizedBox(width: 8),
            Text(
              'Offline Model Required',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Obx(() {
          final isDownloading = stt?.isDownloadingModel.value ?? false;
          final progress = stt?.downloadProgress.value ?? 0.0;
          final status = stt?.statusMessage.value ?? '';

          if (isDownloading) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(status, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: progress > 0 ? progress : null),
                const SizedBox(height: 8),
                Text(
                  '${(progress * 100).toStringAsFixed(1)}% complete',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.offline_bolt_rounded,
                      size: 18,
                      color: Colors.blue,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '100% on-device inference. No internet needed after download.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
        actions: [
          TextButton(
            onPressed: () {
              stt?.cancelDownload();
              Get.back();
            },
            child: const Text('Cancel'),
          ),
          Obx(() {
            final isDownloading = stt?.isDownloadingModel.value ?? false;
            if (isDownloading) {
              return const SizedBox.shrink();
            }
            return ElevatedButton.icon(
              onPressed: () async {
                final success = await stt?.downloadModel();
                if (success == true) {
                  Get.back();
                  Get.snackbar(
                    'Model Ready',
                    'Whisper Base loaded successfully! Speech recognition is ready offline.',
                    snackPosition: SnackPosition.BOTTOM,
                    backgroundColor: Colors.green.shade800,
                    colorText: Colors.white,
                  );
                }
              },
              icon: const Icon(Icons.download_rounded, size: 16),
              label: const Text('Download Model'),
            );
          }),
        ],
      ),
    );
  }

  Future<String> _generateAiResponseWithFallback(
    String transcribedText, {
    void Function(String sentence)? onSentence,
    void Function()? onResetStream,
  }) async {
    final aiService = ai;
    if (aiService == null || !aiService.isConfigured) {
      throw StateError(
        'AI service is not configured. Configure an AI provider in Settings.',
      );
    }

    try {
      final reply = await aiService.generateSessionReply(
        userInput: transcribedText,
        transcriptHistory: transcriptMessages,
        sessionController: Get.isRegistered<SessionController>()
            ? Get.find<SessionController>()
            : null,
        detectedLanguageCode: stt?.detectedLanguage.value.code,
        onSentence: onSentence,
        onResetStream: onResetStream,
      );
      if (reply.trim().isEmpty) {
        throw StateError('AI provider returned an empty response.');
      }
      return reply.trim();
    } catch (e) {
      debugPrint('[InterviewSessionController] AI generation error: $e');
      rethrow;
    }
  }

  void playAiResponse(String text, {String? utteranceId}) {
    if (isEndingSession.value || sessionEndTime.value != null || isClosed) {
      return;
    }
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.speak(text, utteranceId: utteranceId);
    }
  }

  void enqueueAiSentence(String sentence, {String? utteranceId}) {
    if (isEndingSession.value || sessionEndTime.value != null || isClosed) {
      return;
    }
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.enqueueSentence(sentence, utteranceId: utteranceId);
    }
  }

  void stopSpeech() {
    if (Get.isRegistered<TtsService>()) {
      if (TtsService.to.isPlaying.value && _lastTtsEndedAt == null) {
        _ttsInterruptedAt ??= DateTime.now();
      }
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
    stopSpeech();
    isAiGenerating.value = false;
    _timer?.cancel();
    isListening.value = false;
    isTranscribing.value = false;
    if (stt != null && stt!.sttState.value.isRecording) {
      stt!.cancelRecording();
    }
    _markSessionCancelled();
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

  Future<void> endSession() async {
    if (isEndingSession.value) return;
    isEndingSession.value = true;

    stopSpeech();
    isAiGenerating.value = false;
    _timer?.cancel();
    isListening.value = false;
    isTranscribing.value = false;
    if (stt != null && stt!.sttState.value.isRecording) {
      stt!.cancelRecording();
    }
    final now = DateTime.now();
    sessionEndTime.value = now;

    final progressController = AppProgressDialogController(
      title: 'Analyzing your session...',
      message: 'Extracting conversation transcript and language patterns...',
      progress: 0.20,
      currentStageIndex: 0,
      stages: const [
        'Analyzing session',
        'Generating AI Feedback',
        'Saving session data',
      ],
    );

    // Show the animated progress dialog between Chat and Feedback screens
    if (Get.overlayContext != null || Get.context != null) {
      Get.dialog(
        AppProgressDialog(controller: progressController),
        barrierDismissible: false,
      );
    }

    try {
      final isTest =
          !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
      final stepDelay = isTest
          ? Duration.zero
          : const Duration(milliseconds: 400);

      if (stepDelay > Duration.zero) {
        await Future.delayed(stepDelay);
      }

      // Stage 2: AI Feedback Generation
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
          evaluation = await ai!.generateSessionEvaluation(
            transcriptHistory: transcriptMessages,
            module: module,
            role: sessionCtrl?.targetJobRole.value,
            topic: sessionCtrl != null &&
                    sessionCtrl.isCustomTopic &&
                    sessionCtrl.customTopicController.text.trim().isNotEmpty
                ? sessionCtrl.customTopicController.text.trim()
                : sessionCtrl?.selectedTopic.value,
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
            personality: sessionCtrl?.selectedPersonality.value.label,
            conversationStyle: sessionCtrl?.selectedConversationStyle.value.label,
            goal: 'Fluency & Confidence',
            dialect: sessionCtrl?.selectedDialect.value.label,
          );
        } catch (e) {
          debugPrint('[InterviewSessionController] AI evaluation error: $e');
        }
      }

      // Fallback evaluation if AI generation was unavailable or threw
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

      if (stepDelay > Duration.zero) {
        await Future.delayed(stepDelay);
      }

      // Stage 3: Saving session & database persistence
      progressController.updateStage(
        title: 'Saving session data...',
        message: 'Writing session metrics, scores, and history to database...',
        progress: 0.88,
        stageIndex: 2,
      );

      final sessionId = _activeSessionId.isNotEmpty
          ? _activeSessionId
          : 'chat_${now.millisecondsSinceEpoch}';
      final sessionItem = ChatSessionItem(
        id: sessionId,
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
        HomeController.to.addChatSession(sessionItem);
      }
      if (Get.isRegistered<ProfileController>()) {
        ProfileController.to.onSessionCompleted(sessionItem);
      }
      if (Get.isRegistered<ProgressController>()) {
        ProgressController.to.onSessionCompleted(sessionItem);
      }

      // Keep dialog visible until database saving is fully completed
      await _persistCompleteSession(sessionItem, evaluation);

      // Finalize progress
      progressController.complete(
        title: 'Feedback Ready!',
        message: 'Opening your detailed review...',
      );

      if (stepDelay > Duration.zero) {
        await Future.delayed(const Duration(milliseconds: 250));
      }

      // Dismiss dialog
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
      };

      stopSpeech();
      // Navigate to the Feedback Screen only after successful completion
      Get.toNamed(AppRoutes.reviewFeedback, arguments: navigationArgs);
    } catch (e, stack) {
      debugPrint(
        '[InterviewSessionController] Error in endSession: $e\n$stack',
      );
      if (Get.isDialogOpen == true) {
        Get.back();
      }
      Get.snackbar(
        'Session Notice',
        'Could not complete evaluation: $e',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isEndingSession.value = false;
    }
  }

  Future<void> _persistCompleteSession(
      ChatSessionItem session,
      SessionEvaluationResult evaluation,
      ) async {
    if (!_canPersistToDb) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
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
          messages: transcriptMessages.toList(),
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

      // Persist completion, 11 decimal scores, and categorized review_feedback
      final durationSec = math.max(
        elapsedDuration.value.inSeconds,
        session.duration.inSeconds,
      );
      await AppDatabase.instance.practiceTrackingDao.completeSession(
        session.id,
        endedAt: session.endTime ?? DateTime.now(),
        durationSeconds: durationSec,
        status: 'completed',
      );

      final reviewId = 'rev_${session.id}';
      final decimalScores = evaluation.resolvedDecimalScores(session.module);
      final review = SessionReviewRecord(
        id: reviewId,
        sessionId: session.id,
        module: session.module,
        summary: evaluation.summary,
        scores: decimalScores,
        createdAt: session.endTime ?? DateTime.now(),
      );
      final feedbackEntries = evaluation.resolvedFeedbackItems(
        reviewId: reviewId,
        sessionId: session.id,
      );
      await AppDatabase.instance.practiceTrackingDao.saveReviewAndFeedback(
        review: review,
        feedbackItems: feedbackEntries,
      );
    } catch (e) {
      debugPrint(
        '[InterviewSessionController] Error persisting complete session: $e',
      );
    }
  }

  Future<void> _persistActiveSessionStart() async {
    if (!_canPersistToDb || _activeSessionId.isEmpty) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final sessionCtrl = Get.isRegistered<SessionController>()
          ? Get.find<SessionController>()
          : null;
      final isEnglish = sessionCtrl?.selectedModule.value ==
          PracticeModule.englishConversation;
      final module = isEnglish
          ? PracticeModule.englishConversation
          : PracticeModule.mockInterview;
      final title = isEnglish
          ? (sessionCtrl?.selectedTopic.value ?? 'Daily English Practice')
          : '${sessionCtrl?.targetJobRole.value ?? "Software Engineer"} Mock';

      final profile = await AppDatabase.instance.userProfileDao.getProfile();
      final enrollmentNo = profile?.enrollmentNo ?? 'Not Set';

      // Ensure parent chat_sessions row exists for live transcript_messages FK
      await AppDatabase.instance.chatSessionDao.insertSession(
        ChatSessionItem(
          id: _activeSessionId,
          title: title,
          module: module,
          updatedAt: sessionStartTime.value,
          startTime: sessionStartTime.value,
          score: null,
          messageCount: 0,
        ),
      );

      await AppDatabase.instance.practiceTrackingDao.upsertSession(
        SessionRecord(
          id: _activeSessionId,
          userId: 1,
          enrollmentNo: enrollmentNo,
          module: module,
          title: title,
          status: 'active',
          durationSeconds: 0,
          startedAt: sessionStartTime.value,
          typeOrTopic: isEnglish
              ? sessionCtrl?.selectedTopic.value
              : sessionCtrl?.selectedInterviewType.value.label,
          roleOrPersonality: isEnglish
              ? sessionCtrl?.selectedPersonality.value.label
              : sessionCtrl?.targetJobRole.value,
          companyOrStyle: isEnglish
              ? sessionCtrl?.selectedConversationStyle.value.label
              : sessionCtrl?.targetCompanyController.text.trim(),
          difficulty: isEnglish
              ? sessionCtrl?.englishDifficulty.value.label
              : sessionCtrl?.mockDifficulty.value.label,
          language: isEnglish
              ? sessionCtrl?.selectedDialect.value.label
              : _resolveActiveLanguageLabel(),
          educationOrGoal: isEnglish
              ? 'Fluency & Confidence'
              : sessionCtrl?.selectedEducation.value,
        ),
      );

      final skills = <SessionSkillRecord>[
        if (sessionCtrl != null) ...[
          for (final s in sessionCtrl.selectedTechnicalSkills)
            SessionSkillRecord(
              sessionId: _activeSessionId,
              skillName: s,
              skillCategory: 'technical',
            ),
          for (final s in sessionCtrl.selectedSoftSkills)
            SessionSkillRecord(
              sessionId: _activeSessionId,
              skillName: s,
              skillCategory: 'soft',
            ),
        ],
      ];
      await AppDatabase.instance.practiceTrackingDao
          .insertSkills(_activeSessionId, skills);
    } catch (e) {
      debugPrint(
          '[InterviewSessionController] Note persisting live session start: $e');
    }
  }

  String _resolveActiveLanguageLabel() {
    switch (stt?.detectedLanguage.value.code.toLowerCase().trim()) {
      case 'hi':
        return 'Hindi';
      case 'gu':
        return 'Gujarati';
      default:
        return 'English';
    }
  }

  Future<void> _persistAiTurn(TranscriptMessage aiMessage) async {
    if (!_canPersistToDb || _activeSessionId.isEmpty) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final now = DateTime.now();
      _persistedQuestionSeq++;
      final questionId = 'q_${_activeSessionId}_$_persistedQuestionSeq';
      _currentQuestionId = questionId;

      await AppDatabase.instance.transcriptMessageDao.insertMessage(
        _activeSessionId,
        aiMessage,
        createdAt: now.millisecondsSinceEpoch,
      );
      await AppDatabase.instance.practiceTrackingDao.insertMessage(
        SessionMessageRecord(
          id: aiMessage.id,
          sessionId: _activeSessionId,
          role: 'assistant',
          content: aiMessage.text,
          createdAt: now,
        ),
      );
      await AppDatabase.instance.practiceTrackingDao.insertQuestion(
        SessionQuestionRecord(
          id: questionId,
          sessionId: _activeSessionId,
          questionIndex: _persistedQuestionSeq,
          questionText: aiMessage.text,
          askedAt: now,
        ),
      );
    } catch (e) {
      debugPrint('[InterviewSessionController] Note persisting AI turn: $e');
    }
  }

  Future<void> _persistUserTurn(
    TranscriptMessage userMessage, {
    required double responseTimeSeconds,
    required DateTime answeredAt,
  }) async {
    if (!_canPersistToDb || _activeSessionId.isEmpty) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.transcriptMessageDao.insertMessage(
        _activeSessionId,
        userMessage,
        createdAt: answeredAt.millisecondsSinceEpoch,
      );
      await AppDatabase.instance.practiceTrackingDao.insertMessage(
        SessionMessageRecord(
          id: userMessage.id,
          sessionId: _activeSessionId,
          role: 'user',
          content: userMessage.text,
          createdAt: answeredAt,
        ),
      );
      await AppDatabase.instance.practiceTrackingDao.insertAnswer(
        SessionAnswerRecord(
          id: 'ans_${userMessage.id}',
          sessionId: _activeSessionId,
          questionId: _currentQuestionId,
          answerText: userMessage.text,
          responseTimeSeconds: responseTimeSeconds,
          answeredAt: answeredAt,
        ),
      );
    } catch (e) {
      debugPrint('[InterviewSessionController] Note persisting user turn: $e');
    }
  }

  Future<void> _markSessionCancelled() async {
    if (!_canPersistToDb || _activeSessionId.isEmpty) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.practiceTrackingDao.completeSession(
        _activeSessionId,
        endedAt: DateTime.now(),
        durationSeconds: elapsedDuration.value.inSeconds,
        status: 'cancelled',
      );
      final existing = await AppDatabase.instance.chatSessionDao
          .getSessionById(_activeSessionId);
      if (existing != null && existing.score == null) {
        await AppDatabase.instance.chatSessionDao
            .deleteSession(_activeSessionId);
      }
    } catch (e) {
      debugPrint(
          '[InterviewSessionController] Note marking session cancelled: $e');
    }
  }

  Future<void> _persistTranscripts(String sessionId) async {
    if (!_canPersistToDb) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.transcriptMessageDao.insertMessages(
        sessionId,
        transcriptMessages.toList(),
      );
    } catch (e) {
      debugPrint(
        '[InterviewSessionController] Note saving transcripts to SQLite: $e',
      );
    }
  }

  @override
  void onClose() {
    _ttsCompletionWorker?.dispose();
    stopSpeech();
    _timer?.cancel();
    if (stt != null && stt!.sttState.value.isRecording) {
      stt!.cancelRecording();
    }
    if (!_isTextInputDisposed) {
      _isTextInputDisposed = true;
      textInputController.dispose();
    }
    super.onClose();
  }
}
