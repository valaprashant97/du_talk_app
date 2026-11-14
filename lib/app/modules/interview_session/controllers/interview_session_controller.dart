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
import '../../../data/models/transcript_message.dart';
import '../../../routes/app_routes.dart';
import '../../home/controllers/home_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../progress/controllers/progress_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../../services/ai_service.dart';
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

  @override
  void onInit() {
    super.onInit();
    _syncLanguageWithSessionSettings();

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
    startSession();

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

    try {
      final aiService = ai;
      if (aiService == null || !aiService.isConfigured) {
        throw StateError('AI service is not configured. Configure an AI provider in Settings.');
      }

      final openingQuestion = await aiService.generateInitialQuestion(
        module: sessionCtrl?.selectedModule.value ?? PracticeModule.mockInterview,
        role: sessionCtrl?.targetJobRole.value,
        topic: sessionCtrl?.selectedTopic.value,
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
      );

      if (openingQuestion.trim().isEmpty) {
        throw Exception('Received empty question from AI.');
      }

      currentQuestionText.value = openingQuestion;
      final initialMsg = TranscriptMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        isAi: true,
        senderName: 'DuTalk AI',
        text: openingQuestion,
        timestamp: DateTimeUtils.formatTime(DateTime.now()),
      );
      transcriptMessages.add(initialMsg);
      playAiResponse(openingQuestion, utteranceId: initialMsg.id);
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
    isTranscribing.value = false;

    if (transcribedText != null && transcribedText.trim().isNotEmpty) {
      await sendUserMessage(transcribedText);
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
  Future<void> sendUserMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || isAiGenerating.value) return;

    if (!_isTextInputDisposed) {
      textInputController.clear();
    }
    stopSpeech();

    final now = DateTime.now();
    final timeStr = DateTimeUtils.formatTime(now);

    final userMessage = TranscriptMessage(
      id: 'user_${now.millisecondsSinceEpoch}',
      isAi: false,
      senderName: 'You',
      text: trimmed,
      timestamp: timeStr,
    );
    transcriptMessages.add(userMessage);

    isAiGenerating.value = true;
    questionErrorMessage.value = '';
    try {
      final aiReplyText = await _generateAiResponseWithFallback(trimmed);
      if (aiReplyText.trim().isEmpty) {
        throw Exception('AI returned empty response.');
      }
      final aiMessage = TranscriptMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        isAi: true,
        senderName: 'DuTalk AI',
        text: aiReplyText,
        timestamp: DateTimeUtils.formatTime(DateTime.now()),
      );
      transcriptMessages.add(aiMessage);
      currentQuestionText.value = aiReplyText;
      questionNumber.value = math.min(
        totalQuestions.value,
        questionNumber.value + 1,
      );

      playAiResponse(aiReplyText, utteranceId: aiMessage.id);
    } catch (e) {
      debugPrint('[InterviewSessionController] Error generating AI question: $e');
      _lastFailedUserMessage = trimmed;
      questionErrorMessage.value =
      'Failed to generate response. Please check your connection and retry.';
    } finally {
      isAiGenerating.value = false;
    }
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

  Future<String> _generateAiResponseWithFallback(String transcribedText) async {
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
    stopSpeech();
    isAiGenerating.value = false;
    _timer?.cancel();
    isListening.value = false;
    isTranscribing.value = false;
    if (stt != null && stt!.sttState.value.isRecording) {
      stt!.cancelRecording();
    }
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

      final sessionItem = ChatSessionItem(
        id: 'chat_${now.millisecondsSinceEpoch}',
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
    } catch (e) {
      debugPrint(
        '[InterviewSessionController] Error persisting complete session: $e',
      );
    }
  }

  Future<void> _persistTranscripts(String sessionId) async {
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
