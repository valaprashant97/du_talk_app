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

  bool get isDesktop =>
      !kIsWeb &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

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
    if (_isTestEnv && Get.key.currentState == null && Get.context == null) {
      return;
    }
    try {
      if (Get.key.currentState != null || Get.context != null) {
        Get.offAllNamed(route);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          try {
            Get.offAllNamed(route);
          } catch (e) {
            debugPrint('[SplashController] Navigation note: $e');
          }
        });
      }
    } catch (e) {
      debugPrint('[SplashController] Navigation note: $e');
    }
  }

  Future<String> checkOnboardingAndNavigate() async {
    _timer?.cancel();
    _timer = null;
    _logoTimer?.cancel();
    _logoTimer = null;

    await _restoreDesktopTitleBar();

    try {
      if (!AppDatabase.instance.isInitialized) {
        if (_isTestEnv) {
          _safeNavigate(AppRoutes.onboarding);
          return AppRoutes.onboarding;
        }
        await AppDatabase.instance.init();
      }

      final completed = await AppDatabase.instance.appSettingsDao
          .getSetting('onboarding_completed');

      bool isStorageCompleted = false;
      if (!_isTestEnv) {
        try {
          final sc = GetStorage().read<dynamic>('onboarding_completed');
          isStorageCompleted = (sc == true || sc == 'true');
        } catch (_) {}
      }

      if (completed == 'true' || isStorageCompleted) {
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
      debugPrint('[SplashController] Navigation routing error: $e');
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
