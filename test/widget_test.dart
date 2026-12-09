import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/constants/app_constants.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/middleware/auth_middleware.dart';
import 'package:du_talk_app/app/middleware/route_log_middleware.dart';
import 'package:du_talk_app/app/modules/home/bindings/home_binding.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/home/views/home_view.dart';
import 'package:du_talk_app/app/modules/home/widgets/desktop_header.dart';
import 'package:du_talk_app/app/modules/home/widgets/sidebar_toggle_icon.dart';
import 'package:du_talk_app/app/modules/home/widgets/theme_toggle_tile.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/progress/controllers/progress_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/modules/settings/controllers/settings_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';
import 'package:du_talk_app/app/routes/app_routes.dart';
import 'package:du_talk_app/app/services/whisper_stt_service.dart';

void main() {
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('DuTalk Desktop Shell loads Sessions by default with no top app bar', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text('Start Practice Session'), findsOneWidget);
    expect(find.text('Mock Interview'), findsWidgets);
    expect(find.text('English Conversation'), findsOneWidget);
    expect(find.text('Start Practice'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('Achievements'), findsNothing);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    expect(find.byTooltip('Switch to Dark Mode'), findsOneWidget);
  });

  testWidgets('DuTalk Desktop Shell navigates between screens without top app bar', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Start Practice Session'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Track your practice activity and improve your communication skills.'), findsOneWidget);
    expect(find.text('Recent Feedback'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Student User'), findsWidgets);
    expect(find.text('Not Set'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance & Theme'), findsOneWidget);
    expect(find.text('Voice Recognition'), findsOneWidget);
    expect(find.text('AI Coach Voice'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    await tester.tap(find.text('Sessions').first);
    await tester.pumpAndSettle();
    expect(find.text('Start Practice Session'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);
  });

  testWidgets('DuTalk Desktop Sidebar theme toggle toggles mode', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.light,
        home: const HomeView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ThemeToggleTile), findsNothing);
    final themeToggleBtn = find.byTooltip('Switch to Dark Mode');
    expect(themeToggleBtn, findsOneWidget);

    await tester.tap(themeToggleBtn);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Switch to Light Mode'), findsOneWidget);

    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pumpAndSettle();

    expect(find.byType(ThemeToggleTile), findsOneWidget);
  });

  testWidgets('DuTalk Desktop Sidebar collapse and expand', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeView(),
      ),
    );
    await tester.pumpAndSettle();

    final controller = Get.find<HomeController>();
    expect(controller.isCollapsed.value, isFalse);

    expect(find.byType(SidebarToggleIcon), findsWidgets);

    final collapseBtn = find.byTooltip('Collapse sidebar');
    expect(collapseBtn, findsOneWidget);
    await tester.tap(collapseBtn);
    await tester.pumpAndSettle();

    expect(controller.isCollapsed.value, isTrue);

    final expandBtn = find.byTooltip('Expand sidebar');
    expect(expandBtn, findsOneWidget);

    await tester.tap(expandBtn);
    await tester.pumpAndSettle();

    expect(controller.isCollapsed.value, isFalse);
    expect(find.byType(SidebarToggleIcon), findsWidgets);
  });

  testWidgets('Responsive auto-collapse on narrow desktop window', (tester) async {
    tester.view.physicalSize = const Size(700, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeView(),
      ),
    );
    await tester.pumpAndSettle();

    final controller = Get.find<HomeController>();
    expect(controller.isCollapsed.value, isTrue);
  });

  testWidgets('Named route navigation with AppPages, Bindings, and Middlewares', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Start Practice Session'), findsOneWidget);
    expect(Get.isRegistered<HomeController>(), isTrue);
    expect(Get.isRegistered<SessionController>(), isTrue);
    expect(Get.isRegistered<ProgressController>(), isTrue);
    expect(Get.isRegistered<ProfileController>(), isTrue);
    expect(Get.isRegistered<SettingsController>(), isTrue);

    final authMw = AuthMiddleware();
    final logMw = RouteLogMiddleware();
    expect(authMw.priority, equals(1));
    expect(logMw.priority, equals(2));
    expect(authMw.redirect('/home'), isNull);
  });

  testWidgets('DuTalk Desktop Settings screen interactions', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system,
        home: const HomeView(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    final settingsCtrl = Get.find<SettingsController>();

    expect(find.text('Appearance & Theme'), findsOneWidget);
    expect(find.text('System Default'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.themeMode.value, equals(ThemeMode.dark));

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.themeMode.value, equals(ThemeMode.light));

    await tester.tap(find.text('System Default'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.themeMode.value, equals(ThemeMode.system));

    expect(find.text('Voice Recognition'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(settingsCtrl.selectedWhisperModel.value, equals(WhisperSttModel.baseEn));

    await tester.ensureVisible(find.text('Low'));
    await tester.tap(find.text('Low'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.selectedWhisperModel.value, equals(WhisperSttModel.tinyEn));
    expect(find.text('Tiny (tiny.en)'), findsOneWidget);

    expect(find.text('AI Coach Voice'), findsOneWidget);
    expect(find.text('Male Voice'), findsOneWidget);
    expect(find.text('Female Voice'), findsOneWidget);
    expect(find.text('Voice Volume'), findsOneWidget);
    expect(find.text('Speech Speed'), findsOneWidget);
    expect(find.text('Test Voice'), findsOneWidget);

    expect(settingsCtrl.selectedVoice.value, equals(CoachVoiceGender.male));
    await tester.ensureVisible(find.text('Female Voice'));
    await tester.tap(find.text('Female Voice'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.selectedVoice.value, equals(CoachVoiceGender.female));

    expect(settingsCtrl.isPlayingTestVoice, isFalse);
    final testVoiceBtn = find.text('Test Voice');
    await tester.ensureVisible(testVoiceBtn);
    await tester.tap(testVoiceBtn);
    await tester.pump();
    expect(settingsCtrl.isPlayingTestVoice, isTrue);
    expect(find.text('Stop Voice'), findsOneWidget);

    await tester.tap(find.text('Stop Voice'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(settingsCtrl.isPlayingTestVoice, isFalse);
    expect(find.text('Test Voice'), findsOneWidget);

    await tester.ensureVisible(find.text('1.25x'));
    await tester.tap(find.text('1.25x'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.speechSpeed.value, equals(1.25));

    await tester.ensureVisible(find.text('Reset Defaults'));
    await tester.tap(find.text('Reset Defaults'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.selectedVoice.value, equals(CoachVoiceGender.male));
    expect(settingsCtrl.speechSpeed.value, equals(1.0));
    expect(settingsCtrl.voiceVolume.value, equals(0.80));
    expect(settingsCtrl.selectedWhisperModel.value, equals(WhisperSttModel.baseEn));
    expect(find.text('Base (base.en)'), findsOneWidget);
  });

  testWidgets('DuTalk Desktop Session Setup screen interactions', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeView(),
      ),
    );
    await tester.pumpAndSettle();

    final sessionCtrl = Get.find<SessionController>();

    expect(sessionCtrl.selectedModule.value, equals(PracticeModule.mockInterview));
    expect(find.text('Mock Interview Configuration'), findsOneWidget);
    expect(find.text('Education / Course'), findsOneWidget);
    expect(find.text('B.Tech (CSE)'), findsOneWidget);
    expect(find.text('Interview Type'), findsOneWidget);
    expect(find.text('Target Job Role'), findsOneWidget);
    expect(find.text('Soft Skills Evaluation Focus'), findsOneWidget);
    expect(find.text('Technical Skills & Stack'), findsOneWidget);

    await tester.tap(find.text('English Conversation'));
    await tester.pumpAndSettle();

    expect(sessionCtrl.selectedModule.value, equals(PracticeModule.englishConversation));
    expect(find.text('English Conversation Configuration'), findsOneWidget);
    expect(find.text('Conversation Topic'), findsOneWidget);
    expect(find.text('AI Coach Personality'), findsOneWidget);
    expect(find.text('Language / Dialect'), findsOneWidget);
    expect(find.text('Correction Mode'), findsOneWidget);
    expect(find.text('Conversation Style'), findsOneWidget);
    expect(find.text('AI Response Style'), findsOneWidget);
    expect(find.text('Fluency & Vocabulary Difficulty'), findsOneWidget);

    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(sessionCtrl.englishDifficulty.value, equals(DifficultyLevel.advanced));

    final startBtn = find.text('Start Practice');
    expect(startBtn, findsOneWidget);
    await tester.ensureVisible(startBtn);
    await tester.tap(startBtn);
    await tester.pump();
    expect(sessionCtrl.isStarting.value, isTrue);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump(const Duration(milliseconds: 500));
  });

  test('HomeController chat management operations', () {
    Get.reset();
    final homeCtrl = Get.put(HomeController());
    final now = DateTime.now();
    homeCtrl.recentChats.assignAll([
      ChatSessionItem(
        id: 'chat_1',
        title: 'Flutter Developer Interview',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(minutes: 15)),
        startTime: now.subtract(const Duration(minutes: 32)),
        endTime: now.subtract(const Duration(minutes: 15)),
        score: 79,
        messageCount: 18,
      ),
      ChatSessionItem(
        id: 'chat_2',
        title: 'Daily Life Conversation',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(hours: 2)),
        startTime: now.subtract(const Duration(hours: 2, minutes: 20)),
        endTime: now.subtract(const Duration(hours: 2)),
        score: 86,
        messageCount: 20,
      ),
    ]);

    expect(homeCtrl.recentChats.length, greaterThanOrEqualTo(2));
    final firstId = homeCtrl.recentChats.first.id;

    homeCtrl.selectChat(firstId);
    expect(homeCtrl.activeChatId.value, equals(firstId));

    homeCtrl.startNewSession();
    expect(homeCtrl.activeChatId.value, isNull);

    homeCtrl.renameChat(firstId, 'Senior Flutter Engineer Mock');
    expect(homeCtrl.recentChats.firstWhere((c) => c.id == firstId).title,
        equals('Senior Flutter Engineer Mock'));

    homeCtrl.deleteChat('chat_2');
    expect(homeCtrl.recentChats.any((c) => c.id == 'chat_2'), isFalse);
  });

  testWidgets('Progress and Profile screens render safely without controller errors across tab switches', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: HomeBinding(),
        getPages: AppPages.routes,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeView(),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Progress
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Track your practice activity and improve your communication skills.'), findsOneWidget);
    expect(find.text('Recent Feedback'), findsOneWidget);

    // Switch to Profile
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Student User'), findsWidgets);

    // Switch back to Progress
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Track your practice activity and improve your communication skills.'), findsOneWidget);
    expect(find.text('Recent Feedback'), findsOneWidget);

    // Switch back to Profile
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Student User'), findsWidgets);

    // Switch back to Sessions and verify text fields work without disposed controller errors
    await tester.tap(find.text('Sessions').first);
    await tester.pumpAndSettle();
    expect(find.text('Start Practice Session'), findsOneWidget);
    expect(find.text('Target Company (Optional)'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Google');
    await tester.pumpAndSettle();
    expect(find.text('Google'), findsOneWidget);

    // Switch to Progress and then back to Sessions
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Recent Feedback'), findsOneWidget);

    await tester.tap(find.text('Sessions').first);
    await tester.pumpAndSettle();
    expect(find.text('Start Practice Session'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
  });
}

