import 'dart:io';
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
    test('defines Base (base.en) and Small (small.en) models', () {
      expect(WhisperSttModel.baseEn.id, equals('base.en'));
      expect(WhisperSttModel.baseEn.label, equals('Base (base.en)'));
      expect(WhisperSttModel.baseEn.whisperModel, equals(WhisperModel.baseEn));
      expect(WhisperSttModel.baseEn.fileName, equals('ggml-base.en.bin'));

      expect(WhisperSttModel.smallEn.id, equals('small.en'));
      expect(WhisperSttModel.smallEn.label, equals('Small (small.en)'));
      expect(WhisperSttModel.smallEn.whisperModel, equals(WhisperModel.smallEn));
      expect(WhisperSttModel.smallEn.fileName, equals('ggml-small.en.bin'));
    });

    test('fromId defaults to baseEn for unknown values', () {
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
    test('switches between Base and Small models and updates status', () async {
      final service = WhisperSttService();
      Get.put<WhisperSttService>(service);
      service.initSync();

      expect(service.selectedModel.value, equals(WhisperSttModel.baseEn));

      await service.selectModel(WhisperSttModel.smallEn);
      expect(service.selectedModel.value, equals(WhisperSttModel.smallEn));
      expect(service.statusMessage.value, contains('Small (small.en)'));

      await service.selectModel(WhisperSttModel.baseEn);
      expect(service.selectedModel.value, equals(WhisperSttModel.baseEn));
      expect(service.statusMessage.value, contains('Base (base.en)'));
    });

    test('getModelPath returns model-specific filename', () async {
      final service = WhisperSttService();
      final basePath = await service.getModelPath(WhisperSttModel.baseEn);
      final smallPath = await service.getModelPath(WhisperSttModel.smallEn);

      expect(basePath, endsWith('ggml-base.en.bin'));
      expect(smallPath, endsWith('ggml-small.en.bin'));
      expect(File(basePath).path, isNot(equals(File(smallPath).path)));
    });
  });

  group('WhisperSttSection Widget', () {
    testWidgets('renders Base and Small options and allows switching', (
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
      expect(find.text('Low'), findsOneWidget);
      expect(find.text('High'), findsOneWidget);

      await tester.tap(find.text('High'));
      await tester.pumpAndSettle();

      expect(
        settingsCtrl.selectedWhisperModel.value,
        equals(WhisperSttModel.smallEn),
      );
      expect(stt.selectedModel.value, equals(WhisperSttModel.smallEn));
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

      // Simulate an already-downloaded Low model in UI state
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
  });
}
