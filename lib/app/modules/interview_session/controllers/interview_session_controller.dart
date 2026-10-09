import 'dart:async';
import 'package:get/get.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/models/chat_session_item.dart';
import '../../../routes/app_routes.dart';
import '../../home/controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';

import '../../../services/tts_service.dart';

class InterviewSessionController extends GetxController {
  final RxBool isListening = false.obs;
  final Rx<DateTime> sessionStartTime = DateTime.now().obs;
  final Rxn<DateTime> sessionEndTime = Rxn<DateTime>();
  final Rx<Duration> elapsedDuration = Duration.zero.obs;

  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    startSession();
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

  void toggleListening(bool listening) {
    isListening.value = listening;
    if (listening && Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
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

  void endSession() {
    stopSpeech();
    _timer?.cancel();
    final now = DateTime.now();
    sessionEndTime.value = now;

    // Save session to HomeController recent chats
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

      final sessionItem = ChatSessionItem(
        id: 'chat_${now.millisecondsSinceEpoch}',
        title: title,
        module: module,
        updatedAt: now,
        startTime: sessionStartTime.value,
        endTime: now,
      );

      HomeController.to.addChatSession(sessionItem);
    }

    Get.toNamed(
      AppRoutes.reviewFeedback,
      arguments: {
        'startTime': sessionStartTime.value,
        'endTime': now,
        'duration': elapsedDuration.value,
      },
    );
  }

  @override
  void onClose() {
    stopSpeech();
    _timer?.cancel();
    super.onClose();
  }
}
