import 'package:get/get.dart';
import '../controllers/interview_session_controller.dart';
import '../../home/controllers/home_controller.dart';
import '../../session/controllers/session_controller.dart';

class InterviewSessionBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<InterviewSessionController>(() => InterviewSessionController());
    if (!Get.isRegistered<HomeController>()) {
      Get.lazyPut<HomeController>(() => HomeController());
    }
    if (!Get.isRegistered<SessionController>()) {
      Get.lazyPut<SessionController>(() => SessionController());
    }
  }
}
