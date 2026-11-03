import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:window_manager/window_manager.dart';
import 'app/data/database/app_database.dart';
import 'app/data/database/app_database_service.dart';
import 'app/services/ai_service.dart';
import 'app/services/tts_service.dart';
import 'app/services/whisper_stt_service.dart';
import 'app/core/constants/app_constants.dart';
import 'app/core/theme/app_theme.dart';
import 'app/routes/app_pages.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!Platform.environment.containsKey('FLUTTER_TEST') &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    try {
      await windowManager.ensureInitialized();
      await windowManager.setAsFrameless();
      await windowManager.setMinimumSize(
        const Size(AppConstants.minDesktopWidth, AppConstants.minDesktopHeight),
      );
    } catch (e) {
      debugPrint('Error initializing window manager: $e');
    }
  }

  try {
    await GetStorage.init();
  } catch (e) {
    debugPrint('GetStorage initialization note: $e');
  }

  AppDatabase.initializeFfiIfNeeded();
  final dbService = AppDatabaseService();
  Get.put<AppDatabaseService>(dbService, permanent: true);
  try {
    await dbService.init();
  } catch (e) {
    debugPrint('AppDatabase initialization note: $e');
  }

  final aiService = AiService();
  Get.put<AiService>(aiService, permanent: true);
  await aiService.init();

  final ttsService = TtsService();
  Get.put<TtsService>(ttsService, permanent: true);
  await ttsService.init();

  final whisperService = WhisperSttService();
  Get.put<WhisperSttService>(whisperService, permanent: true);
  await whisperService.init();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppConstants.appName,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      initialRoute: AppPages.initial,
      getPages: AppPages.routes,
    );
  }
}
