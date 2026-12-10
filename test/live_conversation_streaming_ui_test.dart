import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/controllers/interview_session_controller.dart';
import 'package:du_talk_app/app/modules/interview_session/views/interview_session_view.dart';
import 'package:du_talk_app/app/modules/interview_session/widgets/interview_main_panel.dart';
import 'package:du_talk_app/app/modules/interview_session/widgets/interview_transcript_panel.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';
import 'package:du_talk_app/app/services/ai_service.dart';
import 'package:du_talk_app/app/services/tts_service.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';

class _ControlledStreamingAiService extends AiService {
  StreamController<String>? activeStreamController;

  @override
  bool get isConfigured => true;

  @override
  Stream<String> streamInitialQuestion({
    SessionController? sessionController,
    String? candidateName,
    int totalTarget = 8,
  }) async* {
    yield 'Welcome! Tell me about yourself.';
  }

  @override
  Stream<String> streamSessionReply({
    required String userInput,
    required List<TranscriptMessage> transcriptHistory,
    SessionController? sessionController,
    int totalTarget = 8,
  }) {
    activeStreamController = StreamController<String>();
    return activeStreamController!.stream;
  }
}

class _ReadySttService extends WhisperSttService {
  _ReadySttService() {
    isModelReady.value = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() async {
    if (Get.isRegistered<TtsService>()) {
      await Get.find<TtsService>().stop();
    }
    if (Get.isRegistered<InterviewSessionController>()) {
      Get.find<InterviewSessionController>().onClose();
    }
    Get.reset();
  });

  group('InterviewTranscriptPanel Streaming Bubble Deduplication Tests', () {
    testWidgets(
      'Shows thinking bubble only before AI reply starts streaming, never beneath an active AI bubble',
      (WidgetTester tester) async {
        final messages = <TranscriptMessage>[
          const TranscriptMessage(
            id: 'ai_0',
            isAi: true,
            senderName: 'DuTalk AI',
            text: 'Hi! How has your day been going so far?',
            timestamp: '5:26 PM',
          ),
          const TranscriptMessage(
            id: 'user_1',
            isAi: false,
            senderName: 'You',
            text: 'I am now working on my project. The project name is Beutel.',
            timestamp: '5:27 PM',
          ),
        ];

        // Phase 1: Waiting for first token in English Conversation mode -> 1 thinking bubble shown
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: Scaffold(
              body: InterviewTranscriptPanel(
                isGenerating: true,
                isConversationMode: true,
                messages: messages,
                onSendMessage: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('AI Thinking...'), findsOneWidget);
        expect(find.text('Thinking of next question...'), findsNothing);
        expect(find.text('AI is formulating a response...'), findsOneWidget);

        // Phase 2: First AI sentences arrive while stream is still open (isGenerating == true)
        final streamingMessages = [
          ...messages,
          const TranscriptMessage(
            id: 'ai_1',
            isAi: true,
            senderName: 'DuTalk AI',
            text: "That's fantastic! Beutel - it's a really cool name.",
            timestamp: '5:27 PM',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: Scaffold(
              body: InterviewTranscriptPanel(
                isGenerating: true,
                isConversationMode: true,
                messages: streamingMessages,
                onSendMessage: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();

        // Duplicate "AI Thinking..." bubble MUST NOT appear below the active DuTalk AI bubble
        expect(find.text('AI Thinking...'), findsNothing);
        expect(find.text('Thinking of next question...'), findsNothing);
        expect(find.text("That's fantastic! Beutel - it's a really cool name."), findsOneWidget);
        expect(find.text('Typing...'), findsOneWidget);

        // Phase 3: Stream completes -> inline streaming indicator disappears and input unlocks
        final finishedMessages = [
          ...messages,
          const TranscriptMessage(
            id: 'ai_1',
            isAi: true,
            senderName: 'DuTalk AI',
            text: "That's fantastic! Beutel - it's a really cool name. What does it do?",
            timestamp: '5:27 PM',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: Scaffold(
              body: InterviewTranscriptPanel(
                isGenerating: false,
                isConversationMode: true,
                messages: finishedMessages,
                onSendMessage: (_) {},
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Typing...'), findsNothing);
        expect(find.text('Type your answer...'), findsOneWidget);
      },
    );
  });

  group('InterviewSessionView Live Streaming Sync Integration Tests', () {
    testWidgets(
      'Center mic pill stays synced as AI is responding while mid-stream bubble renders cleanly without duplicate thinking bubble',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 860);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final mockAi = _ControlledStreamingAiService();
        final mockStt = _ReadySttService();
        final tts = TtsService()..initSync();
        final homeCtrl = HomeController();
        final sessionCtrl = SessionController()
          ..selectModule(PracticeModule.englishConversation);
        final profileCtrl = ProfileController();

        Get.put<AiService>(mockAi, permanent: true);
        Get.put<WhisperSttService>(mockStt, permanent: true);
        Get.put<TtsService>(tts, permanent: true);
        Get.put<HomeController>(homeCtrl, permanent: true);
        Get.put<SessionController>(sessionCtrl, permanent: true);
        Get.put<ProfileController>(profileCtrl, permanent: true);

        final ctrl = Get.put(InterviewSessionController());
        addTearDown(() async {
          if (mockAi.activeStreamController != null &&
              !mockAi.activeStreamController!.isClosed) {
            await mockAi.activeStreamController!.close();
          }
          ctrl.onClose();
        });

        await tester.pumpWidget(
          GetMaterialApp(
            getPages: AppPages.routes,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const InterviewSessionView(),
          ),
        );
        await tester.pump();
        await tts.stop();
        await tester.pump();

        // Start a user turn
        final submitFuture = ctrl.submitUserMessage(
          'I am now working on my project. The project name is Beutel.',
        );
        await tester.pump();

        // Before first token: shimmer + 1 thinking bubble + mic says Thinking (NOT ready)
        expect(find.byKey(const ValueKey('question_shimmer_placeholder')), findsOneWidget);
        expect(find.text('AI Thinking...'), findsOneWidget);
        expect(find.text('Thinking'), findsOneWidget);
        expect(find.text('Microphone ready — Tap to speak'), findsNothing);

        // Emit first completed sentence while stream is still open:
        // Live streaming MUST immediately display text on screen AND start TTS!
        mockAi.activeStreamController!.add("That's fantastic! ");
        await tester.pump();
        mockAi.activeStreamController!.add("Beutel - it's a really cool name. ");
        await tester.pump();

        expect(
          find.descendant(
            of: find.byType(InterviewMainPanel),
            matching: find.textContaining("That's fantastic!"),
          ),
          findsOneWidget,
        );
        expect(tts.isPlaying.value, isTrue);
        expect(find.byKey(const ValueKey('question_shimmer_placeholder')), findsNothing);
        expect(find.text('AI Thinking...'), findsNothing);
        expect(find.text('Thinking of next question...'), findsNothing);
        expect(find.text('Typing...'), findsOneWidget);
        expect(find.text('Thinking'), findsOneWidget);
        expect(find.text('Microphone ready — Tap to speak'), findsNothing);

        // Attempting to toggle mic on while AI is still generating is safely ignored
        await ctrl.toggleListening(true);
        expect(ctrl.isListening.value, isFalse);

        // Finish stream with the follow-up question
        mockAi.activeStreamController!.add('What does it do?');
        await mockAi.activeStreamController!.close();
        await submitFuture;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(ctrl.isAiGenerating.value, isFalse);
        expect(
          find.descendant(
            of: find.byType(InterviewMainPanel),
            matching: find.text(
              "That's fantastic! Beutel - it's a really cool name. What does it do?",
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(InterviewTranscriptPanel),
            matching: find.text(
              "That's fantastic! Beutel - it's a really cool name. What does it do?",
            ),
          ),
          findsOneWidget,
        );
        expect(tts.isPlaying.value, isTrue);
        expect(find.text('AI Thinking...'), findsNothing);
        expect(find.text('Typing...'), findsNothing);
        expect(find.text('Thinking'), findsNothing);
        expect(find.text('Microphone ready — Tap to speak'), findsOneWidget);
        expect(find.text('Type your answer...'), findsOneWidget);

        await tts.stop();
        ctrl.pauseSession();
      },
    );
  });
}
