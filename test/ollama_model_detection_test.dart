import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:du_talk_app/app/data/enums/ai_provider.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/modules/settings/controllers/settings_controller.dart';
import 'package:du_talk_app/app/modules/settings/widgets/ai_provider_section.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _FakeHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _FakeHttpAdapter(this.handler);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  static ResponseBody json(Map<String, dynamic> body, int statusCode) {
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  static ResponseBody ndjsonStream(List<Map<String, dynamic>> chunks) {
    final payload = chunks.map(jsonEncode).join('\n');
    return ResponseBody.fromString(
      payload,
      200,
      headers: {
        Headers.contentTypeHeader: ['application/x-ndjson'],
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('Ollama Model Detection & Verification', () {
    test('Fetches exact model tags from /api/tags without stripping tags', () async {
      final ai = AiService();
      Get.put<AiService>(ai);
      ai.initSync();
      ai.setDio(
        Dio()
          ..httpClientAdapter = _FakeHttpAdapter((options) async {
            if (options.path.endsWith('/api/tags')) {
              return _FakeHttpAdapter.json({
                'models': [
                  {'name': 'llama3.2:1b'},
                  {'name': 'qwen3.5:4b'},
                  {'name': 'gemma3:1b'},
                ],
              }, 200);
            }
            return _FakeHttpAdapter.json({}, 404);
          }),
      );

      final models = await ai.fetchAvailableModels(provider: AiProvider.ollama);
      expect(models, equals(['llama3.2:1b', 'qwen3.5:4b', 'gemma3:1b']));
      expect(ai.availableOllamaModels, equals(models));
      // Auto-selects first exact tagged model when none was selected
      expect(ai.ollamaModel.value, equals('llama3.2:1b'));
    });

    test(
      'testConnection distinguishes reachable Ollama server from missing model',
      () async {
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();
        ai.setOllamaModel('llama3.2'); // Missing tag!
        ai.setDio(
          Dio()
            ..httpClientAdapter = _FakeHttpAdapter((options) async {
              if (options.path.endsWith('/api/tags')) {
                return _FakeHttpAdapter.json({
                  'models': [
                    {'name': 'llama3.2:1b'},
                    {'name': 'qwen3.5:4b'},
                  ],
                }, 200);
              }
              return _FakeHttpAdapter.json({}, 404);
            }),
        );

        final missingResult = await ai.testConnection();
        expect(missingResult.isServerReachable, isTrue);
        expect(missingResult.isModelAvailable, isFalse);
        expect(missingResult.isSuccess, isFalse);
        expect(ai.lastServerConnected.value, isTrue);
        expect(ai.lastModelAvailable.value, isFalse);
        expect(ai.lastConnectionSuccess.value, isFalse);
        expect(missingResult.message, contains('not installed'));
        expect(missingResult.message, contains('llama3.2:1b'));

        // Selecting exact installed model succeeds
        ai.setOllamaModel('llama3.2:1b');
        final okResult = await ai.testConnection();
        expect(okResult.isServerReachable, isTrue);
        expect(okResult.isModelAvailable, isTrue);
        expect(okResult.isSuccess, isTrue);
        expect(ai.lastConnectionSuccess.value, isTrue);
      },
    );

    test(
      'verifyActiveProviderAndModel rejects untagged/missing model and accepts exact tag',
      () async {
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();
        ai.setDio(
          Dio()
            ..httpClientAdapter = _FakeHttpAdapter((options) async {
              if (options.path.endsWith('/api/tags')) {
                return _FakeHttpAdapter.json({
                  'models': [
                    {'name': 'llama3.2:1b'},
                    {'name': 'gemma3:1b'},
                  ],
                }, 200);
              }
              return _FakeHttpAdapter.json({}, 404);
            }),
        );

        // No model selected
        final emptyRes = await ai.verifyActiveProviderAndModel();
        expect(emptyRes.isAvailable, isFalse);
        expect(
          emptyRes.failureReason,
          equals(AiVerificationFailureReason.modelUnreachable),
        );

        // Untagged prefix must NOT falsely pass
        ai.setOllamaModel('llama3.2');
        final prefixRes = await ai.verifyActiveProviderAndModel();
        expect(prefixRes.isAvailable, isFalse);
        expect(prefixRes.errorMessage, contains('not installed'));
        expect(prefixRes.suggestion, contains('ollama pull llama3.2'));
        expect(prefixRes.suggestion, contains('llama3.2:1b'));

        // Exact installed tag succeeds
        ai.setOllamaModel('llama3.2:1b');
        final okRes = await ai.verifyActiveProviderAndModel();
        expect(okRes.isAvailable, isTrue);
        expect(okRes.modelName, equals('llama3.2:1b'));
      },
    );

    testWidgets(
      'Settings UI displays exact tagged models and Refresh button reloads /api/tags',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        var tagCallCount = 0;
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();
        ai.setDio(
          Dio()
            ..httpClientAdapter = _FakeHttpAdapter((options) async {
              if (options.path.endsWith('/api/tags')) {
                tagCallCount++;
                return _FakeHttpAdapter.json({
                  'models': tagCallCount == 1
                      ? [
                          {'name': 'llama3.2:1b'},
                          {'name': 'qwen3.5:4b'},
                        ]
                      : [
                          {'name': 'llama3.2:1b'},
                          {'name': 'qwen3.5:4b'},
                          {'name': 'gemma3:1b'},
                        ],
                }, 200);
              }
              return _FakeHttpAdapter.json({}, 404);
            }),
        );

        final settingsCtrl = Get.put(SettingsController());
        await settingsCtrl.fetchAiModels();

        await tester.pumpWidget(
          GetMaterialApp(
            theme: ThemeData.light(),
            home: const Scaffold(
              body: SingleChildScrollView(child: AiProviderSection()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byKey(const Key('ollama_model_dropdown')), findsOneWidget);
        expect(find.text('llama3.2:1b'), findsOneWidget);
        expect(find.text('gemma3:1b'), findsNothing);

        // Tap Refresh button -> reloads /api/tags and adds gemma3:1b to dropdown
        await tester.tap(find.byKey(const Key('refresh_ollama_models_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(tagCallCount, equals(2));

        // Open dropdown to verify all exact tagged models are listed
        await tester.tap(find.byKey(const Key('ollama_model_dropdown')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('qwen3.5:4b'), findsWidgets);
        expect(find.text('gemma3:1b'), findsWidgets);

        // Select gemma3:1b from dropdown
        await tester.tap(find.text('gemma3:1b').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(ai.ollamaModel.value, equals('gemma3:1b'));

        // Tap Test Connection -> displays connection status as a Snackbar (not inline)
        await tester.tap(find.text('Test Connection'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.textContaining('Connected to Ollama. Model "gemma3:1b" is installed and ready'),
          findsOneWidget,
        );
        // Advance past the 4s Snackbar timer so testWidgets has no pending timers
        await tester.pump(const Duration(seconds: 5));
      },
    );

    test(
      'Retry Question uses the currently selected Ollama model',
      () async {
        final requestedModels = <String>[];
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();
        ai.setOllamaModel('missing:model');
        ai.setDio(
          Dio()
            ..httpClientAdapter = _FakeHttpAdapter((options) async {
              if (options.path.endsWith('/api/chat')) {
                final rawData = options.data;
                final Map<String, dynamic> data = rawData is String
                    ? jsonDecode(rawData) as Map<String, dynamic>
                    : Map<String, dynamic>.from(rawData as Map);
                final model = data['model']?.toString() ?? '';
                requestedModels.add(model);
                if (model != 'llama3.2:1b') {
                  return _FakeHttpAdapter.json(
                    {'error': "model '$model' not found"},
                    404,
                  );
                }
                return _FakeHttpAdapter.ndjsonStream([
                  {
                    'message': {
                      'role': 'assistant',
                      'content': 'Hello! Tell me about your Flutter experience.',
                    },
                    'done': false,
                  },
                  {
                    'message': {'role': 'assistant', 'content': ''},
                    'done': true,
                  },
                ]);
              }
              return _FakeHttpAdapter.json({}, 404);
            }),
        );

        final sessionCtrl = Get.put(SessionController());
        final interviewCtrl = Get.put(InterviewSessionController());

        // Wait for initial question generation (which uses 'missing:model' and fails)
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(requestedModels, contains('missing:model'));
        expect(interviewCtrl.questionErrorMessage.value, isNotEmpty);

        // User updates selected model to llama3.2:1b and clicks Retry Question
        ai.setOllamaModel('llama3.2:1b');
        await interviewCtrl.retryQuestion();

        expect(requestedModels.last, equals('llama3.2:1b'));
        expect(interviewCtrl.questionErrorMessage.value, isEmpty);
        expect(
          interviewCtrl.transcriptMessages.any(
            (m) => m.isAi && m.text.contains('Flutter experience'),
          ),
          isTrue,
        );
        // Clean up session controller reference
        expect(sessionCtrl.isClosed, isFalse);
      },
    );
  });
}
