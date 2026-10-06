import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../progress/controllers/progress_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../settings/controllers/settings_controller.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<HomeController>(HomeController(), permanent: true);
    Get.put<SessionController>(SessionController(), permanent: true);
    Get.put<ProgressController>(ProgressController(), permanent: true);
    Get.put<ProfileController>(ProfileController(), permanent: true);
    Get.put<SettingsController>(SettingsController(), permanent: true);
  }
}
