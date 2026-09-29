import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';
import '../../progress/controllers/progress_controller.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../settings/controllers/settings_controller.dart';

class HomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HomeController>(() => HomeController());
    Get.lazyPut<SessionController>(() => SessionController());
    Get.lazyPut<ProgressController>(() => ProgressController());
    Get.lazyPut<ProfileController>(() => ProfileController());
    Get.lazyPut<SettingsController>(() => SettingsController());
  }
}
