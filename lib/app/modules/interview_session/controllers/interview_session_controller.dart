import 'package:get/get.dart';

class InterviewSessionController extends GetxController {
  final RxBool isListening = false.obs;

  void toggleListening(bool listening) {
    isListening.value = listening;
  }
}
