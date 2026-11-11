import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:window_manager/window_manager.dart';

import '../../../data/database/app_database.dart';
import '../../../routes/app_routes.dart';

class SplashController extends GetxController {
  final RxBool isLogoVisible = false.obs;
  Timer? _timer;
  Timer? _logoTimer;
  bool _isNavigating = false;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  bool get isDesktop =>
      !kIsWeb &&
      !_isTestEnv &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  void onInit() {
    super.onInit();
    _logoTimer = Timer(const Duration(milliseconds: 100), () {
      isLogoVisible.value = true;
    });
    _timer = Timer(const Duration(seconds: 2), checkOnboardingAndNavigate);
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
    if (_isTestEnv && Get.key.currentContext == null) return;
    try {
      if (Get.key.currentContext != null) {
        Get.offNamed(route);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          try {
            if (Get.currentRoute != route) {
              Get.offNamed(route);
            }
          } catch (e) {
            debugPrint('[SplashController] Post-frame navigation note: $e');
          }
        });
      }
    } catch (e) {
      debugPrint('[SplashController] Navigation note: $e');
    }
  }

  Future<String> checkOnboardingAndNavigate() async {
    if (_isNavigating) return Get.currentRoute;
    _isNavigating = true;

    _timer?.cancel();
    _timer = null;
    _logoTimer?.cancel();
    _logoTimer = null;

    await _restoreDesktopTitleBar();

    try {
      if (!AppDatabase.instance.isInitialized) {
        if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
          _safeNavigate(AppRoutes.onboarding);
          return AppRoutes.onboarding;
        }
        await AppDatabase.instance.init();
      }

      final completed = await AppDatabase.instance.appSettingsDao
          .getSetting('onboarding_completed');

      bool isCompleted = completed == 'true';
      if (!isCompleted && !_isTestEnv) {
        try {
          final gsVal = GetStorage().read('onboarding_completed');
          if (gsVal == true || gsVal == 'true') {
            isCompleted = true;
            await AppDatabase.instance.appSettingsDao
                .setSetting('onboarding_completed', 'true');
          }
        } catch (_) {}
      }

      if (isCompleted) {
        _safeNavigate(AppRoutes.home);
        return AppRoutes.home;
      }

      // Check if user has mid-onboarding progress saved
      final draftStep = await AppDatabase.instance.appSettingsDao
          .getSetting('onboarding_current_step');

      // If user has never started onboarding and has pre-existing user data,
      // they are upgrading from an older version -> mark onboarding complete without overwriting
      if (draftStep == null) {
        final profile =
            await AppDatabase.instance.userProfileDao.getProfile();

        // Check for real, non-demo sessions
        int realSessionCount = 0;
        try {
          final res = await AppDatabase.instance.db.rawQuery(
            "SELECT COUNT(*) FROM chat_sessions WHERE id NOT IN ('chat_1', 'chat_2', 'chat_3', 'chat_4', 'chat_5')",
          );
          if (res.isNotEmpty && res.first.values.isNotEmpty) {
            realSessionCount = int.tryParse(res.first.values.first.toString()) ?? 0;
          }
        } catch (_) {}

        final hasExistingData = (profile != null &&
                profile.fullName.trim().isNotEmpty &&
                profile.fullName != 'Student User' &&
                profile.enrollmentNo != 'Not Set') ||
            realSessionCount > 0;

        if (hasExistingData) {
          await AppDatabase.instance.appSettingsDao
              .setSetting('onboarding_completed', 'true');
          if (!_isTestEnv) {
            try {
              GetStorage().write('onboarding_completed', true);
            } catch (_) {}
          }
          _safeNavigate(AppRoutes.home);
          return AppRoutes.home;
        }
      }

      // First time launch or resuming mid-onboarding
      _safeNavigate(AppRoutes.onboarding);
      return AppRoutes.onboarding;
    } catch (e) {
      debugPrint('[SplashController] Navigation routing note: $e');
      _safeNavigate(AppRoutes.onboarding);
      return AppRoutes.onboarding;
    }
  }

  @override
  void onClose() {
    _timer?.cancel();
    _logoTimer?.cancel();
    super.onClose();
  }
}
