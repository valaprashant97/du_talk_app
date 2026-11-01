import 'package:get/get.dart';
import '../controllers/settings_controller.dart';
import '../../../services/ai_service.dart';
import '../../../services/tts_service.dart';

class SettingsBinding extends Bindings {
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
    Get.lazyPut<SettingsController>(() => SettingsController(), fenix: true);
  }
}
