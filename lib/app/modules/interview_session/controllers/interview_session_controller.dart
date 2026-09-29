import 'package:get/get.dart';
import '../../../data/services/stt_service.dart';

class InterviewSessionController extends GetxController {
  final RxBool _manualListening = false.obs;

  bool get isListening {
    if (Get.isRegistered<SttService>()) {
      return SttService.to.isListening.value;
    }
    return _manualListening.value;
  }

  bool get isProcessing {
    if (Get.isRegistered<SttService>()) {
      return SttService.to.isProcessing.value;
    }
    return false;
  }

  String get lastTranscribedText {
    if (Get.isRegistered<SttService>()) {
      return SttService.to.transcribedText.value;
    }
    return '';
  }

  Future<void> toggleListening(bool active) async {
    if (Get.isRegistered<SttService>()) {
      final stt = SttService.to;
      if (active) {
        await stt.startListening();
      } else {
        await stt.stopListeningAndTranscribe();
      }
    } else {
      _manualListening.value = active;
    }
  }
}
