import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import '../../../routes/app_routes.dart';

class SplashController extends GetxController {
  final RxBool isLogoVisible = false.obs;
  Timer? _timer;

  bool get isDesktop =>
      !kIsWeb &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  void onInit() {
    super.onInit();
    Future.delayed(const Duration(milliseconds: 100), () {
      isLogoVisible.value = true;
    });
    _timer = Timer(const Duration(seconds: 2), _navigateToHome);
  }

  Future<void> _restoreDesktopTitleBar() async {
    if (isDesktop) {
      try {
        await windowManager.setTitleBarStyle(TitleBarStyle.normal);
      } catch (e) {
        debugPrint('Error restoring desktop title bar: $e');
      }
    }
  }

  Future<void> _navigateToHome() async {
    await _restoreDesktopTitleBar();
    Get.offNamed(AppRoutes.home);
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }
}
