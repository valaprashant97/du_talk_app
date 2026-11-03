import 'package:get/get.dart';
import '../../../data/database/app_database.dart';
import '../../../data/database/app_database_service.dart';
import '../controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../progress/controllers/progress_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../../services/ai_service.dart';
import '../../../services/tts_service.dart';

class HomeBinding extends Bindings {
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
    if (!Get.isRegistered<TtsService>()) {
      final tts = TtsService();
      Get.put<TtsService>(tts, permanent: true);
      tts.initSync();
    }
    Get.put<HomeController>(HomeController(), permanent: true);
    Get.put<SessionController>(SessionController(), permanent: true);
    Get.put<ProgressController>(ProgressController(), permanent: true);
    Get.put<ProfileController>(ProfileController(), permanent: true);
    Get.put<SettingsController>(SettingsController(), permanent: true);
  }
}
