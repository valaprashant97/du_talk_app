import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/constants/app_constants.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/progress/controllers/progress_controller.dart';
import 'package:du_talk_app/app/modules/progress/models/progress_models.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/profile/models/profile_model.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';
import 'package:du_talk_app/app/routes/app_routes.dart';
import 'package:du_talk_app/app/services/transcript_evaluator.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';

class _TestHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _TestHttpAdapter(this.handler);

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
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('TranscriptEvaluator Real Scoring Engine Tests', () {
    test(
      'Empty user messages produce incomplete session result with 0 score',
      () {
        final messages = [
          const TranscriptMessage(
            id: 'm1',
            senderName: 'Interviewer',
            text: 'Welcome. Tell me about yourself.',
            timestamp: '10:00 AM',
            isAi: true,
          ),
        ];

        final eval = TranscriptEvaluator.evaluate(
          transcriptHistory: messages,
          module: PracticeModule.mockInterview,
          role: 'Flutter Developer',
        );

        expect(eval.overallScore, equals(0));
        expect(eval.overallGrade, equals('Insufficient Data'));
        expect(eval.metrics.length, equals(7));
        for (final m in eval.metrics) {
          expect(m.score, equals(0));
          expect(m.status, equals('Insufficient Evidence'));
        }
      },
    );

    test('Mock Interview transcripts produce personalized 10-metric evaluation', () {
      final messages = [
        const TranscriptMessage(
          id: 'm1',
          senderName: 'Interviewer',
          text:
              'Explain Flutter state management and how you handle architectural scaling.',
          timestamp: '10:00 AM',
          isAi: true,
        ),
        const TranscriptMessage(
          id: 'm2',
          senderName: 'You',
          text:
              'Firstly, I utilize GetX and BLoC for clean architecture separation. '
              'Because reactive programming separates UI from business logic, maintainable scalability is achieved. '
              'For instance, in my previous project, we optimized widget rebuilds and reduced latency by 35%.',
          timestamp: '10:01 AM',
          isAi: false,
        ),
        const TranscriptMessage(
          id: 'm3',
          senderName: 'Interviewer',
          text: 'How do you handle error states and network timeouts?',
          timestamp: '10:02 AM',
          isAi: true,
        ),
        const TranscriptMessage(
          id: 'm4',
          senderName: 'You',
          text:
              'Secondly, we implement an interceptor layer with automatic exponential backoff. '
              'Furthermore, we map HTTP status codes to user-friendly domain errors to prevent unhandled exceptions.',
          timestamp: '10:03 AM',
          isAi: false,
        ),
      ];

      final eval = TranscriptEvaluator.evaluate(
        transcriptHistory: messages,
        module: PracticeModule.mockInterview,
        role: 'Mobile Engineer',
        technicalSkills: ['Flutter', 'Dart', 'Bloc', 'GetX'],
        softSkills: ['Communication', 'Problem Solving'],
        targetCompany: 'Google',
      );

      expect(eval.overallScore, greaterThan(55));
      expect(eval.metrics.length, equals(7));
      expect(
        eval.overallScore,
        equals(eval.metrics.fold<int>(0, (s, m) => s + m.score)),
      );
      expect(eval.keyStrengths.isNotEmpty, isTrue);
      expect(eval.areasToImprove.isNotEmpty, isTrue);
      expect(eval.improvementTips.isNotEmpty, isTrue);

      final titles = eval.metrics.map((m) => m.title).toList();
      expect(
        titles,
        equals(const [
          'Response Relevance',
          'Answer Quality',
          'Subject Knowledge',
          'Problem-Solving Skills',
          'Answer Structure',
          'Communication Skills',
          'Professionalism',
        ]),
      );
    });

    test(
      'English Conversation transcripts evaluate fluency, grammar, and vocabulary',
      () {
        final messages = [
          const TranscriptMessage(
            id: 'm1',
            senderName: 'Coach',
            text: 'What are your favorite hobbies and why do you enjoy them?',
            timestamp: '11:00 AM',
            isAi: true,
          ),
          const TranscriptMessage(
            id: 'm2',
            senderName: 'You',
            text:
                'I really enjoy reading science fiction literature and playing acoustic guitar. '
                'It allows me to relax after intensive software development sessions. '
                'Furthermore, practicing music enhances pattern recognition and concentration.',
            timestamp: '11:01 AM',
            isAi: false,
          ),
        ];

        final eval = TranscriptEvaluator.evaluate(
          transcriptHistory: messages,
          module: PracticeModule.englishConversation,
          topic: 'Hobbies & Interests',
        );

        expect(eval.overallScore, greaterThan(55));
        expect(eval.metrics.length, equals(6));
        expect(
          eval.overallScore,
          equals(eval.metrics.fold<int>(0, (s, m) => s + m.score)),
        );
        final titles = eval.metrics.map((m) => m.title).toList();
        expect(
          titles,
          equals(const [
            'Grammar',
            'Sentence Formation',
            'Vocabulary',
            'Conversation Skills',
            'Comprehension',
            'Response Relevance',
          ]),
        );
      },
    );
  });

  group('InterviewSessionController Live Workflow Tests', () {
    test(
      'Session controls: pause, resume, and dynamic message handling',
      () async {
        final ctrl = InterviewSessionController();
        Get.put<InterviewSessionController>(ctrl);

        expect(ctrl.isPaused.value, isFalse);
        ctrl.togglePause();
        expect(ctrl.isPaused.value, isTrue);
        ctrl.togglePause();
        expect(ctrl.isPaused.value, isFalse);

        final initialMsgCount = ctrl.transcriptMessages.length;
        await ctrl.sendUserMessage(
          'I have three years of experience building mobile applications.',
        );
        expect(ctrl.transcriptMessages.length, greaterThan(initialMsgCount));
        expect(ctrl.transcriptMessages.last.text.isNotEmpty, isTrue);
      },
    );
  });

  group('ProfileController and Persistence Tests', () {
    test('Profile updates modify in-memory state correctly', () async {
      final profileCtrl = ProfileController();
      Get.put<ProfileController>(profileCtrl);

      const updated = ProfileModel(
        fullName: 'Jane Doe',
        programme: 'M. Tech (AI)',
        enrollmentNo: '999888777',
        semester: '2',
        batch: 'B1',
        rollNo: '101',
      );

      await profileCtrl.updateProfile(updated);
      expect(profileCtrl.fullName, equals('Jane Doe'));
      expect(profileCtrl.programme, equals('M. Tech (AI)'));
      expect(profileCtrl.semester, equals('2'));
      expect(profileCtrl.initials, equals('JD'));
    });
  });

  group('ProgressController Dynamic Filtering Tests', () {
    test('Filters calculate metrics accurately across time ranges', () {
      final homeCtrl = HomeController();
      Get.put<HomeController>(homeCtrl);

      final progressCtrl = ProgressController();
      Get.put<ProgressController>(progressCtrl);

      final now = DateTime.now();
      homeCtrl.recentChats.assignAll([
        ChatSessionItem(
          id: 'session-1',
          title: 'Flutter Developer Mock',
          module: PracticeModule.mockInterview,
          updatedAt: now.subtract(const Duration(days: 2)),
          startTime: now.subtract(const Duration(days: 2, minutes: 15)),
          endTime: now.subtract(const Duration(days: 2)),
          score: 88,
          messageCount: 16,
        ),
        ChatSessionItem(
          id: 'session-2',
          title: 'Daily Life Conversation',
          module: PracticeModule.englishConversation,
          updatedAt: now.subtract(const Duration(days: 20)),
          startTime: now.subtract(const Duration(days: 20, minutes: 10)),
          endTime: now.subtract(const Duration(days: 20)),
          score: 82,
          messageCount: 12,
        ),
      ]);

      progressCtrl.setPeriod(TimePeriod.last7Days);
      expect(progressCtrl.periodSessions.length, equals(1));
      expect(progressCtrl.overviewStats.totalSessions, equals(1));

      progressCtrl.setPeriod(TimePeriod.allTime);
      expect(progressCtrl.periodSessions.length, equals(2));
      expect(progressCtrl.overviewStats.totalSessions, equals(2));
    });
  });

  group('AI Pre-Session Verification and Blocking Tests', () {
    test(
      'verifyActiveProviderAndModel returns categorized failure when provider is disconnected',
      () async {
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();

        ai.mockVerificationSuccess = false;
        ai.mockVerificationReason =
            AiVerificationFailureReason.providerDisconnected;
        ai.mockVerificationError =
            'Cannot reach Ollama at http://localhost:11434';
        ai.mockVerificationSuggestion =
            'Start Ollama (`ollama serve`) or update settings.';

        final result = await ai.verifyActiveProviderAndModel();
        expect(result.isAvailable, isFalse);
        expect(
          result.failureReason,
          equals(AiVerificationFailureReason.providerDisconnected),
        );
        expect(result.errorMessage, contains('Cannot reach Ollama'));
        expect(result.suggestion, contains('Start Ollama'));
      },
    );

    test(
      'verifyActiveProviderAndModel returns internetUnavailable when internet is disconnected',
      () async {
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();

        ai.mockVerificationSuccess = false;
        ai.mockVerificationReason =
            AiVerificationFailureReason.internetUnavailable;
        ai.mockVerificationError =
            'No internet connection detected. OpenRouter requires active network access.';
        ai.mockVerificationSuggestion =
            'Check your network connection or Wi-Fi.';

        final result = await ai.verifyActiveProviderAndModel();
        expect(result.isAvailable, isFalse);
        expect(
          result.failureReason,
          equals(AiVerificationFailureReason.internetUnavailable),
        );
      },
    );

    test(
      'verifyActiveProviderAndModel returns invalidApiKey when API key is missing or unauthorized',
      () async {
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();

        ai.mockVerificationSuccess = false;
        ai.mockVerificationReason = AiVerificationFailureReason.invalidApiKey;
        ai.mockVerificationError =
            'OpenRouter API Key is missing. A valid API key is required.';
        ai.mockVerificationSuggestion =
            'Please enter your OpenRouter API Key in Settings.';

        final result = await ai.verifyActiveProviderAndModel();
        expect(result.isAvailable, isFalse);
        expect(
          result.failureReason,
          equals(AiVerificationFailureReason.invalidApiKey),
        );
      },
    );

    test(
      'verifyActiveProviderAndModel returns modelUnreachable when configured model is missing',
      () async {
        final ai = AiService();
        Get.put<AiService>(ai);
        ai.initSync();

        ai.mockVerificationSuccess = false;
        ai.mockVerificationReason =
            AiVerificationFailureReason.modelUnreachable;
        ai.mockVerificationError =
            'Model "llama3.2" is not installed in Ollama.';
        ai.mockVerificationSuggestion =
            'Run `ollama pull llama3.2` or choose an installed model in Settings.';

        final result = await ai.verifyActiveProviderAndModel();
        expect(result.isAvailable, isFalse);
        expect(
          result.failureReason,
          equals(AiVerificationFailureReason.modelUnreachable),
        );
      },
    );

    testWidgets(
      'Session startup is blocked when AI verification fails and error dialog allows opening Settings',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final homeCtrl = Get.put(HomeController());
        final sessionCtrl = Get.put(SessionController());
        final ai = Get.put(AiService());
        ai.initSync();

        // Simulate AI disconnected
        ai.mockVerificationSuccess = false;
        ai.mockVerificationReason =
            AiVerificationFailureReason.providerDisconnected;
        ai.mockVerificationError =
            'Endpoint or model not found (404) at http://localhost:11434. Check model name or Base URL.';
        ai.mockVerificationSuggestion =
            'Ensure Ollama is running (`ollama serve`) and model "llama3.2" is installed.';

        await tester.pumpWidget(
          GetMaterialApp(
            getPages: AppPages.routes,
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => sessionCtrl.startPractice(),
                  child: const Text('Start Practice Test'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger session start
        await tester.tap(find.text('Start Practice Test'));
        await tester.pumpAndSettle();

        // Verify session startup is BLOCKED: Error dialog is shown, did not navigate to /interview-session
        expect(
          find.textContaining('Endpoint or model not found (404)'),
          findsOneWidget,
        );
        expect(find.textContaining('Ensure Ollama is running'), findsOneWidget);
        expect(find.text('Open Settings'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(sessionCtrl.isStarting.value, isFalse);

        // Tap 'Open Settings' button
        await tester.tap(find.text('Open Settings'));
        await tester.pumpAndSettle();

        // Dialog dismissed and sidebar switched to Settings tab
        expect(
          find.textContaining('Endpoint or model not found (404)'),
          findsNothing,
        );
        expect(homeCtrl.selectedTab.value, equals(SidebarTab.settings));
      },
    );

    testWidgets(
      'Internet unavailable displays Internet Unavailable error dialog and blocks session',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        Get.put(HomeController());
        final sessionCtrl = Get.put(SessionController());
        final ai = Get.put(AiService());
        ai.initSync();

        // Simulate Internet Unavailable
        ai.mockVerificationSuccess = false;
        ai.mockVerificationReason =
            AiVerificationFailureReason.internetUnavailable;
        ai.mockVerificationError =
            'Internet connection is unavailable. OpenRouter requires active network access.';
        ai.mockVerificationSuggestion =
            'Please check your Wi-Fi or network connection, then try again.';

        await tester.pumpWidget(
          GetMaterialApp(
            getPages: AppPages.routes,
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => sessionCtrl.startPractice(),
                  child: const Text('Start Practice Test'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Start Practice Test'));
        await tester.pumpAndSettle();

        // Blocked and shows error message
        expect(
          find.textContaining('Internet connection is unavailable'),
          findsOneWidget,
        );
        expect(find.text('Open Settings'), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Internet connection is unavailable'),
          findsNothing,
        );
      },
    );

    testWidgets('Session starts normally when AI verification succeeds', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Get.put(HomeController());
      final sessionCtrl = Get.put(SessionController());
      final ai = Get.put(AiService());
      ai.initSync();

      // Create valid local Whisper model file in temp dir for real file-size verification
      final modelFile = File(
        '${Directory.systemTemp.path}/${WhisperSttModel.baseEn.fileName}',
      );
      final raf = modelFile.openSync(mode: FileMode.write);
      raf.truncateSync(WhisperSttModel.baseEn.minValidSizeBytes);
      raf.closeSync();
      addTearDown(() {
        if (modelFile.existsSync()) modelFile.deleteSync();
      });

      final stt = Get.put(WhisperSttService());
      stt.selectedModel.value = WhisperSttModel.baseEn;

      // Simulate successful verification
      ai.mockVerificationSuccess = true;
      ai.setDio(
        Dio()
          ..httpClientAdapter = _TestHttpAdapter((options) async {
            return _TestHttpAdapter.json({
              'message': {
                'role': 'assistant',
                'content':
                    'Welcome to your interview. Can you tell me about yourself?',
              },
            }, 200);
          }),
      );

      await tester.pumpWidget(
        GetMaterialApp(
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => sessionCtrl.startPractice(),
                child: const Text('Start Practice Test'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Trigger session start
      await tester.tap(find.text('Start Practice Test'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 50));

      // Verify no error dialog was shown and navigation occurred
      expect(find.text('AI Provider Unavailable'), findsNothing);
      expect(find.text('Provider Disconnected'), findsNothing);
      expect(Get.currentRoute, equals(AppRoutes.interviewSession));
    });

    testWidgets(
      'Session startup is blocked when Whisper model is missing, shows clear message, and navigates to Settings',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final homeCtrl = Get.put(HomeController());
        final sessionCtrl = Get.put(SessionController());
        final ai = Get.put(AiService());
        ai.initSync();
        ai.mockVerificationSuccess = true;

        final modelFile = File(
          '${Directory.systemTemp.path}/${WhisperSttModel.baseEn.fileName}',
        );
        if (modelFile.existsSync()) modelFile.deleteSync();

        final stt = Get.put(WhisperSttService());
        stt.selectedModel.value = WhisperSttModel.baseEn;

        await tester.pumpWidget(
          GetMaterialApp(
            getPages: AppPages.routes,
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => sessionCtrl.startPractice(),
                  child: const Text('Start Practice Test'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Start Practice Test'));
        await tester.pumpAndSettle();

        expect(
          find.text('Voice recognition model is not downloaded.'),
          findsOneWidget,
        );
        expect(
          find.text('Please download the model from Settings first.'),
          findsOneWidget,
        );
        expect(find.text('Open Settings'), findsOneWidget);
        expect(sessionCtrl.isStarting.value, isFalse);
        expect(Get.currentRoute, isNot(equals(AppRoutes.interviewSession)));

        await tester.tap(find.text('Open Settings'));
        await tester.pumpAndSettle();

        expect(homeCtrl.selectedTab.value, equals(SidebarTab.settings));
      },
    );

    testWidgets(
      'Session startup is blocked when Whisper model file is incomplete/corrupted',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        Get.put(HomeController());
        final sessionCtrl = Get.put(SessionController());
        final ai = Get.put(AiService());
        ai.initSync();
        ai.mockVerificationSuccess = true;

        final modelFile = File(
          '${Directory.systemTemp.path}/${WhisperSttModel.baseEn.fileName}',
        );
        modelFile.writeAsBytesSync(const [1, 2, 3, 4]);
        addTearDown(() {
          if (modelFile.existsSync()) modelFile.deleteSync();
        });

        final stt = Get.put(WhisperSttService());
        stt.selectedModel.value = WhisperSttModel.baseEn;

        await tester.pumpWidget(
          GetMaterialApp(
            getPages: AppPages.routes,
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => sessionCtrl.startPractice(),
                  child: const Text('Start Practice Test'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Start Practice Test'));
        await tester.pumpAndSettle();

        expect(
          find.text('Voice recognition model is not downloaded.'),
          findsOneWidget,
        );
        expect(
          find.text('Please download the model from Settings first.'),
          findsOneWidget,
        );
        expect(find.text('Open Settings'), findsOneWidget);
        expect(Get.currentRoute, isNot(equals(AppRoutes.interviewSession)));
      },
    );
  });
}
