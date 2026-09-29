import 'package:get/get.dart';
import '../../../data/services/ai_api_service.dart';
import '../../../data/services/stt_service.dart';
import '../../../data/services/tts_service.dart';
import '../controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../progress/controllers/progress_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../settings/controllers/settings_controller.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<TtsService>()) {
      Get.lazyPut<TtsService>(() => TtsService());
    }
    if (!Get.isRegistered<SttService>()) {
      Get.lazyPut<SttService>(() => SttService());
    }
    if (!Get.isRegistered<AiApiService>()) {
      Get.lazyPut<AiApiService>(() => AiApiService());
    }
    Get.lazyPut<HomeController>(() => HomeController());
    Get.lazyPut<SessionController>(() => SessionController());
    Get.lazyPut<ProgressController>(() => ProgressController());
    Get.lazyPut<ProfileController>(() => ProfileController());
    Get.lazyPut<SettingsController>(() => SettingsController());
  }
}
