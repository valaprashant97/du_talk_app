import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/controllers/home_controller.dart';
import 'package:du_talk_app/controllers/profile_controller.dart';
import 'package:du_talk_app/controllers/progress_controller.dart';
import 'package:du_talk_app/controllers/session_controller.dart';
import 'package:du_talk_app/controllers/settings_controller.dart';
import 'package:du_talk_app/core/app_constants.dart';
import 'package:du_talk_app/core/app_theme.dart';
import 'package:du_talk_app/middleware/auth_middleware.dart';
import 'package:du_talk_app/middleware/route_log_middleware.dart';
import 'package:du_talk_app/routes/app_pages.dart';
import 'package:du_talk_app/routes/app_routes.dart';
import 'package:du_talk_app/screens/home_screen.dart';
import 'package:du_talk_app/screens/widgets/desktop_header.dart';
import 'package:du_talk_app/screens/widgets/sidebar_toggle_icon.dart';
import 'package:du_talk_app/screens/widgets/theme_toggle_tile.dart';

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
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Brand Title
    expect(find.text(AppConstants.appName), findsOneWidget);

    // Verify Default Screen is Sessions screen
    expect(find.text('Start Practice Session'), findsOneWidget);
    expect(find.text('Mock Interview'), findsWidgets);
    expect(find.text('English Conversation'), findsOneWidget);
    expect(find.text('Start Practice'), findsOneWidget);

    // Verify App Bar is REMOVED from Sessions screen
    expect(find.byType(DesktopHeader), findsNothing);

    // Verify Navigation Items are present
    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('Achievements'), findsNothing);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Verify Dark/Light Mode toggle is present in header when expanded
    expect(find.byTooltip('Switch to Dark Mode'), findsOneWidget);
  });

  testWidgets('DuTalk Desktop Shell navigates between screens without top app bar', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Initial: Sessions (No app bar)
    expect(find.text('Start Practice Session'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    // 2. Navigate to Progress (No app bar)
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('This is Progress screen'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    // 3. Navigate to Profile (No app bar)
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('This is Profile screen'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    // 4. Navigate to Settings (No app bar)
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance & Theme'), findsOneWidget);
    expect(find.text('AI Coach Voice'), findsOneWidget);
    expect(find.byType(DesktopHeader), findsNothing);

    // 5. Navigate back to Sessions (No app bar)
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
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.light,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // In expanded mode: theme toggle is in the header, ThemeToggleTile is NOT at the bottom
    expect(find.byType(ThemeToggleTile), findsNothing);
    final themeToggleBtn = find.byTooltip('Switch to Dark Mode');
    expect(themeToggleBtn, findsOneWidget);

    // Tap theme toggle in header
    await tester.tap(themeToggleBtn);
    await tester.pumpAndSettle();

    // Now in dark mode
    expect(find.byTooltip('Switch to Light Mode'), findsOneWidget);

    // Collapse sidebar
    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pumpAndSettle();

    // In collapsed mode: theme toggle is at the bottom via ThemeToggleTile
    expect(find.byType(ThemeToggleTile), findsOneWidget);
  });

  testWidgets('DuTalk Desktop Sidebar collapse and expand with logo hover', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final controller = Get.find<HomeController>();
    expect(controller.isCollapsed.value, isFalse);

    // Verify SidebarToggleIcon is present in expanded mode
    expect(find.byType(SidebarToggleIcon), findsWidgets);

    // Tap collapse button
    final collapseBtn = find.byTooltip('Collapse sidebar');
    expect(collapseBtn, findsOneWidget);
    await tester.tap(collapseBtn);
    await tester.pumpAndSettle();

    expect(controller.isCollapsed.value, isTrue);

    // Verify DuTalk logo is shown at the top of the collapsed sidebar by default
    final expandBtn = find.byTooltip('Expand sidebar');
    expect(expandBtn, findsOneWidget);
    expect(find.byKey(const ValueKey('dutalk_logo')), findsOneWidget);

    // Hover over the logo to reveal the Expand Sidebar icon
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(expandBtn));
    await tester.pumpAndSettle();

    // Verify Expand Sidebar icon appears on hover
    expect(find.byKey(const ValueKey('expand_icon')), findsOneWidget);

    // Tap expand button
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
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeScreen(),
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

    // Test middleware priority
    final authMw = AuthMiddleware();
    final logMw = RouteLogMiddleware();
    expect(authMw.priority, equals(1));
    expect(logMw.priority, equals(2));
    expect(authMw.redirect('/home'), isNull);
  });

  testWidgets('DuTalk Desktop Settings screen interactions (Appearance & AI Coach Voice)', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Settings
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    final settingsCtrl = Get.find<SettingsController>();

    // 1. Verify Appearance & Theme options exist
    expect(find.text('Appearance & Theme'), findsOneWidget);
    expect(find.text('System Default'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    // Tap 'Dark' theme card
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.themeMode.value, equals(ThemeMode.dark));

    // Tap 'Light' theme card
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.themeMode.value, equals(ThemeMode.light));

    // Tap 'System Default' theme card
    await tester.tap(find.text('System Default'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.themeMode.value, equals(ThemeMode.system));

    // 2. Verify AI Coach Voice options exist
    expect(find.text('AI Coach Voice'), findsOneWidget);
    expect(find.text('Male Voice'), findsOneWidget);
    expect(find.text('Female Voice'), findsOneWidget);
    expect(find.text('Voice Volume'), findsOneWidget);
    expect(find.text('Speech Speed'), findsOneWidget);
    expect(find.text('Test Voice'), findsOneWidget);

    // Test Voice Selection
    expect(settingsCtrl.selectedVoice.value, equals(CoachVoiceGender.male));
    await tester.ensureVisible(find.text('Female Voice'));
    await tester.tap(find.text('Female Voice'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.selectedVoice.value, equals(CoachVoiceGender.female));

    // Test Voice Playback Toggle
    expect(settingsCtrl.isPlayingTestVoice.value, isFalse);
    final testVoiceBtn = find.text('Test Voice');
    await tester.ensureVisible(testVoiceBtn);
    await tester.tap(testVoiceBtn);
    await tester.pump();
    expect(settingsCtrl.isPlayingTestVoice.value, isTrue);
    expect(find.text('Stop Voice'), findsOneWidget);

    // Stop Voice Playback
    await tester.tap(find.text('Stop Voice'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.isPlayingTestVoice.value, isFalse);
    expect(find.text('Test Voice'), findsOneWidget);

    // Test Preset Speed Chip (e.g. 1.25x)
    await tester.ensureVisible(find.text('1.25x'));
    await tester.tap(find.text('1.25x'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.speechSpeed.value, equals(1.25));

    // Test Reset Defaults
    await tester.ensureVisible(find.text('Reset Defaults'));
    await tester.tap(find.text('Reset Defaults'));
    await tester.pumpAndSettle();
    expect(settingsCtrl.selectedVoice.value, equals(CoachVoiceGender.male));
    expect(settingsCtrl.speechSpeed.value, equals(1.0));
    expect(settingsCtrl.voiceVolume.value, equals(0.80));
  });

  testWidgets('DuTalk Desktop Session Setup screen interactions', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final sessionCtrl = Get.find<SessionController>();

    // 1. Initial State: Mock Interview is selected
    expect(sessionCtrl.selectedModule.value, equals(PracticeModule.mockInterview));
    expect(find.text('Mock Interview Configuration'), findsOneWidget);
    expect(find.text('Education / Course'), findsOneWidget);
    expect(find.text('B.Tech (CSE)'), findsOneWidget);
    expect(find.text('Interview Type'), findsOneWidget);
    expect(find.text('Target Job Role'), findsOneWidget);
    expect(find.text('Soft Skills Evaluation Focus'), findsOneWidget);
    expect(find.text('Technical Skills & Stack'), findsOneWidget);

    // 2. Switch to English Conversation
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

    // 3. Test Difficulty Pill selection in English Conversation
    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(sessionCtrl.englishDifficulty.value, equals(DifficultyLevel.advanced));

    // 4. Test Start Practice CTA
    final startBtn = find.text('Start Practice');
    expect(startBtn, findsOneWidget);
    await tester.ensureVisible(startBtn);
    await tester.tap(startBtn);
    await tester.pump();
    expect(sessionCtrl.isStarting.value, isTrue);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
  });

  testWidgets('DuTalk Desktop Sidebar Chat History Section interactions',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Get.reset();
    final homeCtrl = Get.put(HomeController());
    Get.put(SessionController());

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Verify Recent Chats Header & Items
    expect(find.text('RECENT CHATS'), findsOneWidget);
    expect(find.text('Software Engineer Mock'), findsOneWidget);
    expect(find.text('Daily Fluency & Idioms'), findsOneWidget);

    // 2. Select a chat
    await tester.tap(find.text('Software Engineer Mock'));
    await tester.pumpAndSettle();
    expect(homeCtrl.activeChatId.value, equals('chat_1'));

    // 3. Tap "+" / New Practice Session button
    final newSessionBtn = find.byTooltip('New Practice Session');
    expect(newSessionBtn, findsOneWidget);
    await tester.tap(newSessionBtn);
    await tester.pumpAndSettle();
    expect(homeCtrl.activeChatId.value, isNull);

    // 4. Rename chat
    homeCtrl.renameChat('chat_1', 'Senior Flutter Engineer Mock');
    await tester.pumpAndSettle();
    expect(find.text('Senior Flutter Engineer Mock'), findsOneWidget);

    // 5. Delete chat
    homeCtrl.deleteChat('chat_2');
    await tester.pumpAndSettle();
    expect(find.text('Daily Fluency & Idioms'), findsNothing);
  });
}
