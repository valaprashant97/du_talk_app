import 'package:get/get.dart';
import '../controllers/interview_session_controller.dart';
import '../../home/controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../../services/ai_service.dart';
import '../../../services/tts_service.dart';

class InterviewSessionBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AiService>()) {
      final ai = AiService();
      Get.put<AiService>(ai, permanent: true);
      ai.initSync();
    }
    if (!Get.isRegistered<TtsService>()) {
      final tts = TtsService();
      Get.put<TtsService>(tts, permanent: true);
      tts.initSync();
    }
    Get.lazyPut<InterviewSessionController>(() => InterviewSessionController());
    if (!Get.isRegistered<HomeController>()) {
      Get.lazyPut<HomeController>(() => HomeController());
    }
    if (!Get.isRegistered<SessionController>()) {
      Get.lazyPut<SessionController>(() => SessionController());
    }
  }
}
