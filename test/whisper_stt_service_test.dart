import 'dart:io';
import 'package:du_talk_app/app/core/constants/stt_constants.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/modules/settings/controllers/settings_controller.dart';
import 'package:du_talk_app/app/modules/settings/widgets/whisper_stt_section.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  group('WhisperSttModel', () {
    test('defines Tiny (Low), Base (Medium), and Small (High) models in order', () {
      expect(
        WhisperSttModel.values,
        equals([
          WhisperSttModel.tinyEn,
          WhisperSttModel.baseEn,
          WhisperSttModel.smallEn,
        ]),
      );

      expect(WhisperSttModel.tinyEn.id, equals('tiny.en'));
      expect(WhisperSttModel.tinyEn.quality, equals(VoiceRecognitionQuality.low));
      expect(WhisperSttModel.tinyEn.qualityLabel, equals('Low'));
      expect(WhisperSttModel.tinyEn.label, equals('Tiny (tiny.en)'));
      expect(WhisperSttModel.tinyEn.shortLabel, equals('Tiny'));
      expect(WhisperSttModel.tinyEn.whisperModel, equals(WhisperModel.tinyEn));
      expect(WhisperSttModel.tinyEn.fileName, equals('ggml-tiny.en.bin'));
      expect(
        WhisperSttModel.tinyEn.downloadUrl,
        endsWith('/ggml-tiny.en.bin'),
      );

      expect(WhisperSttModel.baseEn.id, equals('base.en'));
      expect(
        WhisperSttModel.baseEn.quality,
        equals(VoiceRecognitionQuality.medium),
      );
      expect(WhisperSttModel.baseEn.qualityLabel, equals('Medium'));
      expect(WhisperSttModel.baseEn.label, equals('Base (base.en)'));
      expect(WhisperSttModel.baseEn.shortLabel, equals('Base'));
      expect(WhisperSttModel.baseEn.whisperModel, equals(WhisperModel.baseEn));
      expect(WhisperSttModel.baseEn.fileName, equals('ggml-base.en.bin'));
      expect(
        WhisperSttModel.baseEn.downloadUrl,
        endsWith('/ggml-base.en.bin'),
      );

      expect(WhisperSttModel.smallEn.id, equals('small.en'));
      expect(
        WhisperSttModel.smallEn.quality,
        equals(VoiceRecognitionQuality.high),
      );
      expect(WhisperSttModel.smallEn.qualityLabel, equals('High'));
      expect(WhisperSttModel.smallEn.label, equals('Small (small.en)'));
      expect(WhisperSttModel.smallEn.shortLabel, equals('Small'));
      expect(WhisperSttModel.smallEn.whisperModel, equals(WhisperModel.smallEn));
      expect(WhisperSttModel.smallEn.fileName, equals('ggml-small.en.bin'));
      expect(
        WhisperSttModel.smallEn.downloadUrl,
        endsWith('/ggml-small.en.bin'),
      );
    });

    test('fromId resolves all three models and defaults to baseEn', () {
      expect(WhisperSttModel.fromId('tiny.en'), equals(WhisperSttModel.tinyEn));
      expect(WhisperSttModel.fromId('base.en'), equals(WhisperSttModel.baseEn));
      expect(
        WhisperSttModel.fromId('small.en'),
        equals(WhisperSttModel.smallEn),
      );
      expect(WhisperSttModel.fromId('unknown'), equals(WhisperSttModel.baseEn));
      expect(WhisperSttModel.fromId(null), equals(WhisperSttModel.baseEn));
    });
  });

  group('WhisperSttService', () {
    test('switches across Tiny, Base, and Small models and updates status and VAD config', () async {
      final service = WhisperSttService();
      Get.put<WhisperSttService>(service);
      service.initSync();

      expect(service.selectedModel.value, equals(WhisperSttModel.baseEn));
      expect(
        service.downloadedModels.keys,
        containsAll(WhisperSttModel.values),
      );

      await service.selectModel(WhisperSttModel.tinyEn);
      expect(service.selectedModel.value, equals(WhisperSttModel.tinyEn));
      expect(service.statusMessage.value, contains('Tiny (tiny.en)'));
      expect(
        service.activeVadConfig.minAbsRms,
        equals(SttConstants.lowSensitivityMinAbsRms),
      );

      await service.selectModel(WhisperSttModel.smallEn);
      expect(service.selectedModel.value, equals(WhisperSttModel.smallEn));
      expect(service.statusMessage.value, contains('Small (small.en)'));
      expect(
        service.activeVadConfig.minAbsRms,
        equals(SttConstants.highSensitivityMinAbsRms),
      );

      await service.selectModel(WhisperSttModel.baseEn);
      expect(service.selectedModel.value, equals(WhisperSttModel.baseEn));
      expect(service.statusMessage.value, contains('Base (base.en)'));
      expect(
        service.activeVadConfig.minAbsRms,
        equals(SttConstants.mediumSensitivityMinAbsRms),
      );
    });

    test('getModelPath returns model-specific filename for all three tiers', () async {
      final service = WhisperSttService();
      final tinyPath = await service.getModelPath(WhisperSttModel.tinyEn);
      final basePath = await service.getModelPath(WhisperSttModel.baseEn);
      final smallPath = await service.getModelPath(WhisperSttModel.smallEn);

      expect(tinyPath, endsWith('ggml-tiny.en.bin'));
      expect(basePath, endsWith('ggml-base.en.bin'));
      expect(smallPath, endsWith('ggml-small.en.bin'));
      expect(
        {File(tinyPath).path, File(basePath).path, File(smallPath).path}.length,
        equals(3),
      );
    });

    test('recognizes valid Tiny model file and deletes it cleanly', () async {
      final service = WhisperSttService();
      Get.put<WhisperSttService>(service);
      service.initSync();

      final tinyPath = await service.getModelPath(WhisperSttModel.tinyEn);
      final tinyFile = File(tinyPath);
      final raf = tinyFile.openSync(mode: FileMode.write);
      raf.truncateSync(WhisperSttModel.tinyEn.minValidSizeBytes);
      raf.closeSync();
      addTearDown(() {
        if (tinyFile.existsSync()) tinyFile.deleteSync();
      });

      final ready = await service.selectModel(WhisperSttModel.tinyEn);
      expect(ready, isTrue);
      expect(service.isModelReady.value, isTrue);
      expect(service.downloadedModels[WhisperSttModel.tinyEn], isTrue);
      expect(service.statusMessage.value, equals('Tiny (tiny.en) ready (Offline)'));

      final deleted = await service.deleteModel(WhisperSttModel.tinyEn);
      expect(deleted, isTrue);
      expect(tinyFile.existsSync(), isFalse);
      expect(service.isModelReady.value, isFalse);
      expect(service.downloadedModels[WhisperSttModel.tinyEn], isFalse);
    });

    test('prevents switching models while recording or transcribing', () async {
      final service = WhisperSttService();
      Get.put<WhisperSttService>(service);
      service.initSync();

      service.sttState.value = SttState.recording;
      final switched = await service.selectModel(WhisperSttModel.tinyEn);
      expect(switched, isFalse);
      expect(service.selectedModel.value, equals(WhisperSttModel.baseEn));
      expect(service.errorMessage.value, isNotNull);
    });
  });

  group('WhisperSttSection Widget', () {
    testWidgets('renders Low, Medium, High segmented control and switches across Tiny, Base, and Small', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);
      stt.initSync();

      final settingsCtrl = SettingsController();
      Get.put<SettingsController>(settingsCtrl);

      await tester.pumpWidget(
        const GetMaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WhisperSttSection(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Voice Recognition'), findsOneWidget);
      final lowFinder = find.text('Low');
      final mediumFinder = find.text('Medium');
      final highFinder = find.text('High');

      expect(lowFinder, findsOneWidget);
      expect(mediumFinder, findsOneWidget);
      expect(highFinder, findsOneWidget);

      // Verify horizontal order: Low -> Medium -> High
      expect(
        tester.getTopLeft(lowFinder).dx,
        lessThan(tester.getTopLeft(mediumFinder).dx),
      );
      expect(
        tester.getTopLeft(mediumFinder).dx,
        lessThan(tester.getTopLeft(highFinder).dx),
      );

      // Default is Medium -> Base (base.en)
      expect(
        settingsCtrl.selectedWhisperModel.value,
        equals(WhisperSttModel.baseEn),
      );
      expect(find.text('Base (base.en)'), findsOneWidget);

      // Switch to Low -> Tiny (tiny.en)
      await tester.tap(lowFinder);
      await tester.pumpAndSettle();
      expect(
        settingsCtrl.selectedWhisperModel.value,
        equals(WhisperSttModel.tinyEn),
      );
      expect(stt.selectedModel.value, equals(WhisperSttModel.tinyEn));
      expect(find.text('Tiny (tiny.en)'), findsOneWidget);

      // Switch to High -> Small (small.en)
      await tester.tap(highFinder);
      await tester.pumpAndSettle();
      expect(
        settingsCtrl.selectedWhisperModel.value,
        equals(WhisperSttModel.smallEn),
      );
      expect(stt.selectedModel.value, equals(WhisperSttModel.smallEn));
      expect(find.text('Small (small.en)'), findsOneWidget);

      // Switch back to Medium -> Base (base.en)
      await tester.tap(mediumFinder);
      await tester.pumpAndSettle();
      expect(
        settingsCtrl.selectedWhisperModel.value,
        equals(WhisperSttModel.baseEn),
      );
      expect(stt.selectedModel.value, equals(WhisperSttModel.baseEn));
      expect(find.text('Base (base.en)'), findsOneWidget);
    });

    testWidgets('shows Delete when ready and deletes model on tap', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);
      stt.initSync();

      // Simulate an already-downloaded Medium (base.en) model in UI state
      stt.isModelReady.value = true;
      stt.downloadedModels[WhisperSttModel.baseEn] = true;

      final settingsCtrl = SettingsController();
      Get.put<SettingsController>(settingsCtrl);

      await tester.pumpWidget(
        const GetMaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WhisperSttSection(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('Download'), findsNothing);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(stt.isModelReady.value, isFalse);
      expect(stt.downloadedModels[WhisperSttModel.baseEn], isFalse);
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('renders cleanly on narrow widths in dark mode and disables tabs while downloading', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final stt = WhisperSttService();
      Get.put<WhisperSttService>(stt);
      stt.initSync();
      stt.isDownloadingModel.value = true;
      stt.downloadProgress.value = 0.45;

      final settingsCtrl = SettingsController();
      Get.put<SettingsController>(settingsCtrl);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: WhisperSttSection(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Low'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('High'), findsOneWidget);
      expect(find.text('Downloading...'), findsOneWidget);
      expect(find.text('45%'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // Tapping another segment while downloading should be disabled
      await tester.tap(find.text('Low'));
      await tester.pump();
      expect(
        settingsCtrl.selectedWhisperModel.value,
        equals(WhisperSttModel.baseEn),
      );
    });
  });
}
