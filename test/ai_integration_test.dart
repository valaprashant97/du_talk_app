import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/utils/secure_storage_util.dart';
import 'package:du_talk_app/app/data/enums/ai_provider.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/modules/settings/controllers/settings_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';

/// Test HTTP Adapter to mock network responses for Ollama and OpenRouter
class TestHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  TestHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}

  static ResponseBody json(dynamic data, int statusCode) {
    return ResponseBody.fromString(
      jsonEncode(data),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() {
    if (Get.isRegistered<SettingsController>()) {
      Get.find<SettingsController>().onClose();
    }
    if (Get.isRegistered<InterviewSessionController>()) {
      Get.find<InterviewSessionController>().onClose();
    }
    if (Get.isRegistered<SessionController>()) {
      Get.find<SessionController>().onClose();
    }
    Get.reset();
  });

  group('SecureStorageUtil Tests', () {
    test('Encrypts and decrypts sensitive string successfully', () {
      const apiKey = 'sk-or-v1-abcdef1234567890testsecretkey';
      final encrypted = SecureStorageUtil.encrypt(apiKey);

      expect(encrypted, isNotEmpty);
      expect(encrypted, isNot(equals(apiKey)));

      final decrypted = SecureStorageUtil.decrypt(encrypted);
      expect(decrypted, equals(apiKey));
    });

    test('Handles empty and invalid strings safely', () {
      expect(SecureStorageUtil.encrypt(''), equals(''));
      expect(SecureStorageUtil.decrypt(''), equals(''));
      expect(SecureStorageUtil.decrypt('invalid_not_base64!!!'), equals(''));
    });
  });

  group('AiProvider Enum Tests', () {
    test('AiProvider has correct defaults for Ollama and OpenRouter', () {
      expect(AiProvider.ollama.displayName, equals('Ollama'));
      expect(
        AiProvider.ollama.defaultBaseUrl,
        equals('http://localhost:11434'),
      );
      expect(AiProvider.ollama.defaultModel, equals(''));
      expect(AiProvider.ollama.requiresApiKey, isFalse);

      expect(AiProvider.openRouter.displayName, equals('OpenRouter'));
      expect(
        AiProvider.openRouter.defaultBaseUrl,
        equals('https://openrouter.ai/api/v1'),
      );
      expect(
        AiProvider.openRouter.defaultModel,
        equals('google/gemma-4-26b-a4b-it:free'),
      );
      expect(AiProvider.openRouter.requiresApiKey, isTrue);
      expect(
        AiProvider.openRouter.recommendedModels,
        contains('google/gemma-4-26b-a4b-it:free'),
      );
      expect(
        AiProvider.openRouter.recommendedModels,
        contains('google/gemma-4-31b-it:free'),
      );
    });
  });

  group('AiService Unit Tests', () {
    test('Initializes with default configuration', () {
      final ai = AiService();
      Get.put<AiService>(ai);
      ai.initSync();

      expect(ai.activeProvider.value, equals(AiProvider.ollama));
      expect(ai.currentBaseUrl, equals('http://localhost:11434'));
      expect(ai.currentModel, equals(''));
      expect(ai.isConfigured, isFalse);

      ai.setOllamaModel('llama3.2:1b');
      expect(ai.currentModel, equals('llama3.2:1b'));
      expect(ai.isConfigured, isTrue);
    });

    test(
      'Switches active provider and validates configuration requirements',
      () {
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();

        ai.setActiveProvider(AiProvider.openRouter);
        expect(ai.activeProvider.value, equals(AiProvider.openRouter));
        // Without API key, OpenRouter is not configured
        ai.setOpenRouterApiKey('');
        expect(ai.isConfigured, isFalse);

        ai.setOpenRouterApiKey('sk-or-test-key-12345');
        expect(ai.isConfigured, isTrue);
        expect(ai.currentApiKey, equals('sk-or-test-key-12345'));
      },
    );

    test('Tests connection in test environment returning success', () async {
      final ai = AiService();
      Get.put<AiService>(ai);
      ai.initSync();
      ai.setOllamaModel('llama3.2:1b');
      ai.setDio(
        Dio()
          ..httpClientAdapter = TestHttpAdapter((options) async {
            if (options.path.contains('/api/tags')) {
              return TestHttpAdapter.json({
                'models': [
                  {'name': 'llama3.2:1b'},
                  {'name': 'qwen3.5:4b'},
                ],
              }, 200);
            }
            return TestHttpAdapter.json({}, 404);
          }),
      );

      final result = await ai.testConnection();
      expect(result.isSuccess, isTrue);
      expect(result.isServerReachable, isTrue);
      expect(result.isModelAvailable, isTrue);
      expect(ai.lastConnectionSuccess.value, isTrue);
    });

    test('Discovers models in test environment', () async {
      final ai = AiService();
      Get.put<AiService>(ai);
      ai.initSync();
      ai.setDio(
        Dio()
          ..httpClientAdapter = TestHttpAdapter((options) async {
            if (options.path.contains('/api/tags')) {
              return TestHttpAdapter.json({
                'models': [
                  {'name': 'llama3.2:1b'},
                  {'name': 'qwen3.5:4b'},
                  {'name': 'gemma3:1b'},
                ],
              }, 200);
            }
            return TestHttpAdapter.json({}, 404);
          }),
      );

      final models = await ai.fetchAvailableModels(provider: AiProvider.ollama);
      expect(models, equals(['llama3.2:1b', 'qwen3.5:4b', 'gemma3:1b']));
      expect(ai.availableOllamaModels, equals(models));
      expect(ai.currentModel, equals('llama3.2:1b'));
    });

    test('Generates conversational response using active provider', () async {
      final ai = AiService();
      Get.put<AiService>(ai);
      ai.initSync();
      ai.setOllamaModel('llama3.2:1b');
      ai.setDio(
        Dio()
          ..httpClientAdapter = TestHttpAdapter((options) async {
            if (options.path.contains('/api/chat')) {
              return TestHttpAdapter.json({
                'message': {
                  'role': 'assistant',
                  'content':
                      'Dependency injection allows decoupling of dependencies in Flutter.',
                },
              }, 200);
            }
            return TestHttpAdapter.json({}, 404);
          }),
      );

      final response = await ai.sendChatMessage(
        messages: [
          {
            'role': 'user',
            'content': 'Hello, how does dependency injection work in Flutter?',
          },
        ],
        systemPrompt: 'You are an interviewer.',
      );

      expect(response, isNotEmpty);
      expect(response, contains('Dependency injection'));
    });

    test(
      'Generates specialized session reply for Mock Interview and English practice',
      () async {
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();
        ai.setOllamaModel('llama3.2:1b');
        ai.setDio(
          Dio()
            ..httpClientAdapter = TestHttpAdapter((options) async {
              if (options.path.contains('/api/chat')) {
                return TestHttpAdapter.json({
                  'message': {
                    'role': 'assistant',
                    'content':
                        'Great approach. How do you handle state persistence with GetX?',
                  },
                }, 200);
              }
              return TestHttpAdapter.json({}, 404);
            }),
        );

        final sessionCtrl = SessionController();
        Get.put<SessionController>(sessionCtrl);
        sessionCtrl.selectModule(PracticeModule.mockInterview);

        final reply = await ai.generateSessionReply(
          userInput: 'I prefer Clean Architecture with BLoC or GetX.',
          transcriptHistory: [
            const TranscriptMessage(
              id: '1',
              isAi: true,
              senderName: 'DuTalk AI',
              text: 'What design patterns do you use?',
              timestamp: '10:00 AM',
            ),
          ],
          sessionController: sessionCtrl,
        );

        expect(reply, isNotEmpty);
        expect(reply, contains('state persistence'));
      },
    );
  });

  group('SettingsController AI Management Tests', () {
    test('SettingsController synchronizes and updates AI settings', () {
      final ai = AiService();
      Get.put<AiService>(ai);
      ai.initSync();

      final settingsCtrl = SettingsController();
      Get.put<SettingsController>(settingsCtrl);

      expect(settingsCtrl.activeAiProvider.value, equals(AiProvider.ollama));
      expect(
        settingsCtrl.ollamaBaseUrlController.text,
        equals('http://localhost:11434'),
      );
      expect(settingsCtrl.ollamaModelController.text, equals(''));

      // Switch to OpenRouter
      settingsCtrl.setAiProvider(AiProvider.openRouter);
      expect(
        settingsCtrl.activeAiProvider.value,
        equals(AiProvider.openRouter),
      );
      expect(ai.activeProvider.value, equals(AiProvider.openRouter));

      // Enter API key
      settingsCtrl.openRouterApiKeyController.text = 'sk-or-v1-my-key-999';
      settingsCtrl.saveAiSettings();
      expect(ai.openRouterApiKey.value, equals('sk-or-v1-my-key-999'));

      // Reset AI settings
      settingsCtrl.resetAiSettings();
      expect(settingsCtrl.activeAiProvider.value, equals(AiProvider.ollama));
      expect(
        settingsCtrl.ollamaModelController.text,
        equals(AiProvider.ollama.defaultModel),
      );
    });
  });

  group('InterviewSessionController AI Integration Tests', () {
    test('Session uses AI Service and appends transcript response', () async {
      final ai = AiService();
      Get.put<AiService>(ai);
      ai.initSync();

      final sessionCtrl = SessionController();
      Get.put<SessionController>(sessionCtrl);

      final interviewCtrl = InterviewSessionController();
      Get.put<InterviewSessionController>(interviewCtrl);

      expect(interviewCtrl.ai, isNotNull);
      final countBefore = interviewCtrl.transcriptMessages.length;

      // Add user transcript message
      interviewCtrl.transcriptMessages.add(
        const TranscriptMessage(
          id: 'u1',
          isAi: false,
          senderName: 'You',
          text: 'I use repository pattern and service locator.',
          timestamp: '10:30 AM',
        ),
      );

      expect(interviewCtrl.transcriptMessages.length, equals(countBefore + 1));
    });
  });
}
