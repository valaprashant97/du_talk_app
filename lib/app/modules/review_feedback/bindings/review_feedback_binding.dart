import 'package:get/get.dart';
import '../controllers/review_feedback_controller.dart';

class ReviewFeedbackBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ReviewFeedbackController>(() => ReviewFeedbackController());
  }
}
