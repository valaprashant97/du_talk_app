import 'package:get/get.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/app_database_service.dart';
import '../../../services/ai_service.dart';
import '../../../services/whisper_stt_service.dart';
import '../controllers/onboarding_controller.dart';

class OnboardingBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AppDatabaseService>()) {
      AppDatabase.initializeFfiIfNeeded();
      final dbService = AppDatabaseService();
      Get.put<AppDatabaseService>(dbService, permanent: true);
    }
    if (!Get.isRegistered<AiService>()) {
      final ai = AiService();
      Get.put<AiService>(ai, permanent: true);
      ai.initSync();
    }
    if (!Get.isRegistered<WhisperSttService>()) {
      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt, permanent: true);
      stt.initSync();
    }
    Get.put<OnboardingController>(OnboardingController());
  }
}
