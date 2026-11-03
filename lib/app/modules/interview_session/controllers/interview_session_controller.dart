import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/database/app_database.dart';
import '../../../data/models/chat_session_item.dart';
import '../../../data/models/transcript_message.dart';
import '../../../routes/app_routes.dart';
import '../../home/controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../../services/ai_service.dart';
import '../../../services/tts_service.dart';
import '../../../services/whisper_stt_service.dart';

class InterviewSessionController extends GetxController {
  final RxBool isListening = false.obs;
  final RxBool isTranscribing = false.obs;
  final Rx<DateTime> sessionStartTime = DateTime.now().obs;
  final Rxn<DateTime> sessionEndTime = Rxn<DateTime>();
  final Rx<Duration> elapsedDuration = Duration.zero.obs;

  Timer? _timer;

  // --- Dynamic Live Transcript Messages ---
  final RxList<TranscriptMessage> transcriptMessages = <TranscriptMessage>[
    const TranscriptMessage(
      id: '1',
      isAi: true,
      senderName: 'DuTalk AI',
      text:
          'Hello! Welcome to your technical interview for the Senior Flutter Developer position. Let\'s start with your architectural experience. What design patterns do you usually prefer in complex Flutter apps?',
      timestamp: '10:21 AM',
    ),
    const TranscriptMessage(
      id: '2',
      isAi: false,
      senderName: 'You',
      text:
          'Hi! Thanks for having me. I usually advocate for Clean Architecture combined with BLoC or GetX depending on project scale. We strictly separate the domain, data, and presentation layers to maintain testability and modularity.',
      timestamp: '10:22 AM',
    ),
    const TranscriptMessage(
      id: '3',
      isAi: true,
      senderName: 'DuTalk AI',
      text:
          'That makes complete sense. How do you approach asynchronous error handling and state propagation across those distinct layers?',
      timestamp: '10:23 AM',
    ),
    const TranscriptMessage(
      id: '4',
      isAi: false,
      senderName: 'You',
      text:
          'In the domain layer, we return Either types or custom Result objects from functional programming. That way, failures are treated as first-class return types rather than uncaught exceptions.',
      timestamp: '10:23 AM',
    ),
    const TranscriptMessage(
      id: '5',
      isAi: true,
      senderName: 'DuTalk AI',
      text:
          'Could you explain the architectural difference between Flutter\'s StatelessWidget and StatefulWidget, and how the Element tree manages their lifecycle during state changes?',
      timestamp: '10:24 AM',
    ),
  ].obs;

  // Stt Service accessor
  WhisperSttService? get stt =>
      Get.isRegistered<WhisperSttService>() ? WhisperSttService.to : null;

  AiService? get ai =>
      Get.isRegistered<AiService>() ? AiService.to : null;
  final RxBool isAiGenerating = false.obs;

  @override
  void onInit() {
    super.onInit();
    _syncLanguageWithSessionSettings();
    _loadTranscriptsFromDbIfAvailable();
    startSession();
  }

  Future<void> _loadTranscriptsFromDbIfAvailable() async {
    if (!kIsWeb &&
        Platform.environment.containsKey('FLUTTER_TEST') &&
        !AppDatabase.instance.isInitialized) {
      return;
    }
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

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsedDuration.value =
          DateTime.now().difference(sessionStartTime.value);
    });
  }

  /// Toggle microphone recording and trigger offline Whisper Base transcription
  Future<void> toggleListening(bool listening) async {
    isListening.value = listening;
    if (listening) {
      stopSpeech();
    }
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    if (listening) {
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
      final now = DateTime.now();
      final timeStr = DateTimeUtils.formatTime(now);

      // Append user's transcribed message
      final userMessage = TranscriptMessage(
        id: 'user_${now.millisecondsSinceEpoch}',
        isAi: false,
        senderName: 'You',
        text: transcribedText.trim(),
        timestamp: timeStr,
      );
      transcriptMessages.add(userMessage);

      // Generate and append follow-up response from AI
      final aiReplyText = await _generateAiResponseWithFallback(transcribedText);
      final aiMessage = TranscriptMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        isAi: true,
        senderName: 'DuTalk AI',
        text: aiReplyText,
        timestamp: DateTimeUtils.formatTime(DateTime.now()),
      );
      transcriptMessages.add(aiMessage);

      // Read aloud the response
      playAiResponse(aiReplyText, utteranceId: aiMessage.id);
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
            Text('Offline Model Required', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
                Text('${(progress * 100).toStringAsFixed(1)}% complete',
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'To use offline Whisper STT for Hindi, English, and Gujarati, download the multilingual Whisper Base model (~142 MB).',
                style: TextStyle(fontSize: 13.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.offline_bolt_rounded, size: 18, color: Colors.blue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '100% on-device inference. No internet needed after download.',
                        style: TextStyle(fontSize: 12, color: Colors.blue, fontWeight: FontWeight.w600),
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
    if (ai != null && ai!.isConfigured) {
      try {
        isAiGenerating.value = true;
        final reply = await ai!.generateSessionReply(
          userInput: transcribedText,
          transcriptHistory: transcriptMessages,
          sessionController: Get.isRegistered<SessionController>()
              ? Get.find<SessionController>()
              : null,
          detectedLanguageCode: stt?.detectedLanguage.value.code,
        );
        if (reply.trim().isNotEmpty) {
          return reply.trim();
        }
      } catch (e) {
        debugPrint('[InterviewSessionController] AI generation error: $e');
        final errorMsg = ai?.lastErrorMessage.value ?? e.toString();
        if (Get.overlayContext != null) {
          Get.snackbar(
            'AI Notice',
            'Using offline fallback. Note: $errorMsg',
            snackPosition: SnackPosition.BOTTOM,
            duration: const Duration(seconds: 4),
          );
        }
      } finally {
        isAiGenerating.value = false;
      }
    }
    return _generateAiFollowUpResponse(transcribedText);
  }

  /// Context-aware AI interviewer follow-up generation matching the detected language
  String _generateAiFollowUpResponse(String userInput) {
    final lang = (stt?.selectedLanguage.value.isAuto == true)
        ? (stt?.detectedLanguage.value ?? stt?.detectLanguage(userInput) ?? WhisperLanguage.english)
        : (stt?.selectedLanguage.value ?? WhisperLanguage.english);
    final isEnglishSession = Get.isRegistered<SessionController>() &&
        Get.find<SessionController>().selectedModule.value ==
            PracticeModule.englishConversation;

    if (lang == WhisperLanguage.hindi) {
      if (isEnglishSession) {
        return 'आपने अपने विचार बहुत अच्छे से व्यक्त किए। साक्षात्कार में इसे थोड़ा और औपचारिक शब्दों में कहना बेहतर रहेगा। क्या आप बता सकते हैं कि इस स्थिति में आपने क्या निर्णय लिया था?';
      }
      return 'बहुत बढ़िया उत्तर! आपने मुख्य बिंदुओं को सही ढंग से समझाया। क्या आप इस समाधान की परफॉरमेंस और एरर हैंडलिंग के बारे में थोड़ा और विस्तार से बता सकते हैं?';
    } else if (lang == WhisperLanguage.gujarati) {
      if (isEnglishSession) {
        return 'ખૂબ સરસ પ્રયાસ! તમારા વિચારો સ્પષ્ટ છે. હવે આ વિષય પર તમારી અંગ્રેજી અભિવ્યક્તિને વધારે પ્રવાહી બનાવવા આગળ વધો. આ અંગે તમારો આગળનો વિચાર શું છે?';
      }
      return 'સરસ ઉત્તર! તમે આર્કિટેક્ચરનું વર્ણન સારું કર્યું. શું તમે સમજાવી શકો કે આમાં સ્ટેટ મેનેજમેન્ટ અને નેટવર્ક કેશિંગ કેવી રીતે ગોઠવશો?';
    } else {
      if (isEnglishSession) {
        return 'That was articulate and well-phrased. Good pacing and sentence construction. Building on that, how would you articulate the impact of that experience on your daily workflow?';
      }
      return 'Great response! You clearly understand the core architectural mechanics. Following up on that, how do you handle asynchronous boundary exceptions and lifecycle disposal in production?';
    }
  }

  void playAiResponse(String text, {String? utteranceId}) {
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
    stopSpeech();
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
          Get.until((route) =>
              route.settings.name == AppRoutes.home || route.isFirst);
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

  void endSession() {
    stopSpeech();
    _timer?.cancel();
    isListening.value = false;
    isTranscribing.value = false;
    if (stt != null && stt!.sttState.value.isRecording) {
      stt!.cancelRecording();
    }
    final now = DateTime.now();
    sessionEndTime.value = now;

    // Save session to HomeController recent chats
    ChatSessionItem? sessionItem;
    if (Get.isRegistered<HomeController>()) {
      final sessionCtrl = Get.isRegistered<SessionController>()
          ? Get.find<SessionController>()
          : null;

      final isEnglish = sessionCtrl?.selectedModule.value ==
          PracticeModule.englishConversation;

      final title = isEnglish
          ? (sessionCtrl?.selectedTopic.value ?? 'Daily English Practice')
          : '${sessionCtrl?.targetJobRole.value ?? "Software Engineer"} Mock';

      final module = isEnglish
          ? PracticeModule.englishConversation
          : PracticeModule.mockInterview;

      sessionItem = ChatSessionItem(
        id: 'chat_${now.millisecondsSinceEpoch}',
        title: title,
        module: module,
        updatedAt: now,
        startTime: sessionStartTime.value,
        endTime: now,
        messageCount: transcriptMessages.length,
      );

      HomeController.to.addChatSession(sessionItem);
      _persistTranscripts(sessionItem.id);
    }

    final navigationArgs = <String, dynamic>{
      'startTime': sessionStartTime.value,
      'endTime': now,
      'duration': elapsedDuration.value,
    };
    if (sessionItem != null) {
      navigationArgs['session'] = sessionItem;
    }

    Get.toNamed(
      AppRoutes.reviewFeedback,
      arguments: navigationArgs,
    );
  }

  Future<void> _persistTranscripts(String sessionId) async {
    if (!kIsWeb &&
        Platform.environment.containsKey('FLUTTER_TEST') &&
        !AppDatabase.instance.isInitialized) {
      return;
    }
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.transcriptMessageDao.insertMessages(
        sessionId,
        transcriptMessages.toList(),
      );
    } catch (e) {
      debugPrint('[InterviewSessionController] Note saving transcripts to SQLite: $e');
    }
  }

  @override
  void onClose() {
    stopSpeech();
    _timer?.cancel();
    if (stt != null && stt!.sttState.value.isRecording) {
      stt!.cancelRecording();
    }
    super.onClose();
  }
}
