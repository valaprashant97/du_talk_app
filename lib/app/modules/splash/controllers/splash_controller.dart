import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import '../../../data/database/app_database.dart';
import '../../../routes/app_routes.dart';
import '../../onboarding/controllers/onboarding_controller.dart';

class SplashController extends GetxController {
  final RxBool isLogoVisible = false.obs;
  Timer? _timer;
  Timer? _logoTimer;
  bool _isNavigating = false;

  bool get isDesktop =>
      !kIsWeb &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  void onInit() {
    super.onInit();
    _logoTimer = Timer(const Duration(milliseconds: 100), () {
      isLogoVisible.value = true;
    });
    _timer = Timer(const Duration(seconds: 2), navigateToHome);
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

  void _safeNavigate(String route) {
    void doNavigate() {
      try {
        if (Get.currentRoute != route) {
          Get.offNamed(route);
        }
      } catch (e) {
        debugPrint('[SplashController] Navigation note: $e');
      }
    }

    if (Get.key.currentContext != null) {
      doNavigate();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => doNavigate());
    }
  }

  /// Initializes the local database if needed and navigates to Onboarding
  /// (until setup is completed) or Home.
  Future<String> navigateToHome() async {
    if (_isNavigating) return Get.currentRoute;
    _isNavigating = true;

    _timer?.cancel();
    _timer = null;
    _logoTimer?.cancel();
    _logoTimer = null;

    await _restoreDesktopTitleBar();

    try {
      if (!AppDatabase.instance.isInitialized &&
          (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST'))) {
        await AppDatabase.instance.init();
      }
    } catch (e) {
      debugPrint('[SplashController] Database init note: $e');
    }

    String targetRoute = AppRoutes.home;
    try {
      if (AppDatabase.instance.isInitialized) {
        final completed = await OnboardingController.isOnboardingCompleted();
        targetRoute = completed ? AppRoutes.home : AppRoutes.onboarding;
      }
    } catch (e) {
      debugPrint('[SplashController] Onboarding check note: $e');
    }

    _safeNavigate(targetRoute);
    return targetRoute;
  }

  @override
  void onClose() {
    _timer?.cancel();
    _logoTimer?.cancel();
    super.onClose();
  }
}
