import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/core/utils/profile_validator.dart';
import 'package:du_talk_app/app/core/utils/secure_storage_util.dart';
import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/data/database/app_database_service.dart';
import 'package:du_talk_app/app/data/enums/ai_provider.dart';
import 'package:du_talk_app/app/data/models/profile_model.dart';
import 'package:du_talk_app/app/modules/onboarding/bindings/onboarding_binding.dart';
import 'package:du_talk_app/app/modules/onboarding/controllers/onboarding_controller.dart';
import 'package:du_talk_app/app/modules/onboarding/views/onboarding_view.dart';
import 'package:du_talk_app/app/modules/onboarding/widgets/step1_welcome.dart';
import 'package:du_talk_app/app/modules/onboarding/widgets/step2_personal_info.dart';
import 'package:du_talk_app/app/modules/onboarding/widgets/step3_ai_provider.dart';
import 'package:du_talk_app/app/modules/onboarding/widgets/step4_setup_complete.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/session/controllers/session_controller.dart';
import 'package:du_talk_app/app/modules/settings/controllers/settings_controller.dart';
import 'package:du_talk_app/app/modules/splash/controllers/splash_controller.dart';
import 'package:du_talk_app/app/routes/app_pages.dart';
import 'package:du_talk_app/app/routes/app_routes.dart';
import 'package:du_talk_app/app/services/ai_service.dart';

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
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late AppDatabase appDatabase;
  late AppDatabaseService dbService;
  late AiService aiService;

  setUp(() async {
    Get.reset();
    appDatabase = AppDatabase.instance;
    await appDatabase.close();
    await appDatabase.init(inMemory: true);

    dbService = AppDatabaseService();
    Get.put<AppDatabaseService>(dbService, permanent: true);

    aiService = AiService();
    Get.put<AiService>(aiService, permanent: true);
    aiService.initSync();
  });

  tearDown(() async {
    Get.reset();
    await appDatabase.close();
  });

  group('ProfileValidator & Initials Tests', () {
    test('Validates required and optional fields accurately', () {
      expect(ProfileValidator.validateFullName(''), isNotNull);
      expect(ProfileValidator.validateFullName('J'), isNotNull);
      expect(ProfileValidator.validateFullName('Jane Doe'), isNull);

      expect(ProfileValidator.validateEmail(''), isNotNull);
      expect(ProfileValidator.validateEmail('invalid-email'), isNotNull);
      expect(ProfileValidator.validateEmail('student@darshan.ac.in'), isNull);

      // Phone is optional
      expect(ProfileValidator.validatePhoneNumber(''), isNull);
      expect(ProfileValidator.validatePhoneNumber(null), isNull);
      expect(ProfileValidator.validatePhoneNumber('123'), isNotNull);
      expect(ProfileValidator.validatePhoneNumber('+1234567890'), isNull);

      expect(ProfileValidator.validateProgramme(''), isNotNull);
      expect(ProfileValidator.validateProgramme('B.Tech CSE'), isNull);

      expect(ProfileValidator.validateSemester(''), isNotNull);
      expect(ProfileValidator.validateSemester('6'), isNull);

      expect(ProfileValidator.validateBatch(''), isNotNull);
      expect(ProfileValidator.validateBatch('2022-2026'), isNull);

      expect(ProfileValidator.validateEnrollmentNo(''), isNotNull);
      expect(ProfileValidator.validateEnrollmentNo('24010101001'), isNull);

      expect(ProfileValidator.validateRollNo(''), isNotNull);
      expect(ProfileValidator.validateRollNo('42'), isNull);
    });

    test('Generates profile initials from first and last word', () {
      expect(ProfileValidator.getInitials('John Doe'), equals('JD'));
      expect(ProfileValidator.getInitials('John Robert Doe'), equals('JD'));
      expect(ProfileValidator.getInitials('   Alice   Wonderland   '), equals('AW'));
      expect(ProfileValidator.getInitials('Prince'), equals('PR'));
      expect(ProfileValidator.getInitials('P'), equals('P'));
      expect(ProfileValidator.getInitials(''), equals('SU'));
      expect(ProfileValidator.getInitials(null), equals('SU'));
    });
  });

  group('Launch Decider & Upgrading Tests (SQLite Grounded)', () {
    test('Fresh install navigates to Onboarding', () async {
      final splashCtrl = SplashController();
      Get.put(splashCtrl);

      final route = await splashCtrl.checkOnboardingAndNavigate();

      expect(route, equals(AppRoutes.onboarding));
    });

    test('Completed onboarding goes directly to Dashboard', () async {
      await appDatabase.appSettingsDao
          .setSetting('onboarding_completed', 'true');

      final splashCtrl = SplashController();
      Get.put(splashCtrl);

      final route = await splashCtrl.checkOnboardingAndNavigate();

      expect(route, equals(AppRoutes.home));
    });

    test('Upgrading existing user with data skips onboarding without overwrite',
        () async {
      // Seed an existing student profile from an earlier version
      const existingProfile = ProfileModel(
        fullName: 'Existing Senior Student',
        programme: 'B.Tech IT',
        enrollmentNo: '99010101999',
        semester: '8',
        batch: '2020-2024',
        rollNo: '99',
        email: 'senior@example.com',
      );
      await appDatabase.userProfileDao.insertOrUpdateProfile(existingProfile);

      final splashCtrl = SplashController();
      Get.put(splashCtrl);

      final route = await splashCtrl.checkOnboardingAndNavigate();

      expect(route, equals(AppRoutes.home));

      // Verify existing data is preserved untouched
      final loaded = await appDatabase.userProfileDao.getProfile();
      expect(loaded?.fullName, equals('Existing Senior Student'));
      expect(loaded?.enrollmentNo, equals('99010101999'));

      final completed = await appDatabase.appSettingsDao
          .getSetting('onboarding_completed');
      expect(completed, equals('true'));
    });

    test('Resumes at saved step with draft data retained', () async {
      // Simulate closing mid-onboarding on Step 2 with draft profile saved
      await appDatabase.appSettingsDao.setSetting('onboarding_current_step', '1');
      const draftProfile = ProfileModel(
        fullName: 'Elena Rostova',
        email: 'elena@example.com',
        phoneNumber: '+15552345678',
        programme: 'M.Sc Artificial Intelligence',
        semester: '2',
        batch: '2025-2027',
        enrollmentNo: '25099887766',
        rollNo: '14',
      );
      await appDatabase.userProfileDao.insertOrUpdateProfile(draftProfile);

      final splashCtrl = SplashController();
      Get.put(splashCtrl);

      final route = await splashCtrl.checkOnboardingAndNavigate();

      expect(route, equals(AppRoutes.onboarding));

      final controller = OnboardingController();
      Get.put(controller);
      if (controller.restoreProgressFuture != null) {
        await controller.restoreProgressFuture;
      }

      expect(controller.currentStep.value, equals(1));
      expect(controller.fullNameController.text, equals('Elena Rostova'));
      expect(controller.avatarInitials.value, equals('ER'));
      expect(controller.enrollmentNoController.text, equals('25099887766'));
    });
  });

  group('AI Provider Testing & Error Handling Tests', () {
    test('Ollama running with models populates dropdown', () async {
      aiService.setDio(Dio()..httpClientAdapter = TestHttpAdapter((options) async {
        if (options.path.contains('/api/tags')) {
          return TestHttpAdapter.json({
            'models': [
              {'name': 'llama3.2'},
              {'name': 'mistral:latest'},
              {'name': 'phi3:mini'},
            ]
          }, 200);
        }
        return TestHttpAdapter.json({}, 404);
      }));

      final controller = OnboardingController();
      Get.put(controller);
      controller.selectedAiProvider.value = AiProvider.ollama;

      await controller.testAiConnection();

      expect(controller.aiTestSuccess.value, isTrue);
      expect(controller.discoveredModels, contains('llama3.2'));
      expect(controller.discoveredModels.length, equals(3));
      expect(controller.selectedModel.value, equals('llama3.2'));
    });

    test('Ollama running with no models shows guidance and retry message', () async {
      aiService.setDio(Dio()..httpClientAdapter = TestHttpAdapter((options) async {
        if (options.path.contains('/api/tags')) {
          return TestHttpAdapter.json({'models': []}, 200);
        }
        return TestHttpAdapter.json({}, 404);
      }));

      final controller = OnboardingController();
      Get.put(controller);
      controller.selectedAiProvider.value = AiProvider.ollama;

      await controller.testAiConnection();

      expect(controller.aiTestSuccess.value, isFalse);
      expect(controller.aiErrorMessage.value,
          contains('no local models were found'));
    });

    test('Ollama not running displays friendly non-technical error', () async {
      aiService.setDio(Dio()..httpClientAdapter = TestHttpAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: 'Connection refused',
        );
      }));

      final controller = OnboardingController();
      Get.put(controller);
      controller.selectedAiProvider.value = AiProvider.ollama;

      await controller.testAiConnection();

      expect(controller.aiTestSuccess.value, isFalse);
      expect(controller.aiErrorMessage.value,
          contains('Make sure Ollama is installed and running'));
    });

    test('OpenRouter valid key validates /auth/key and loads models with search filter',
        () async {
      aiService.setDio(Dio()..httpClientAdapter = TestHttpAdapter((options) async {
        if (options.path.contains('/auth/key')) {
          return TestHttpAdapter.json({
            'data': {'label': 'my-valid-key', 'usage': 0}
          }, 200);
        }
        if (options.path.contains('/models')) {
          return TestHttpAdapter.json({
            'data': [
              {'id': 'meta-llama/llama-3.3-70b-instruct'},
              {'id': 'google/gemini-2.0-flash-001'},
              {'id': 'deepseek/deepseek-chat'},
              {'id': 'openai/gpt-4o-mini'},
            ]
          }, 200);
        }
        return TestHttpAdapter.json({}, 404);
      }));

      final controller = OnboardingController();
      Get.put(controller);
      controller.selectedAiProvider.value = AiProvider.openRouter;
      controller.openRouterApiKeyController.text = 'sk-or-v1-valid-key-12345';

      await controller.testAiConnection();

      expect(controller.aiTestSuccess.value, isTrue);
      expect(controller.discoveredModels.length, equals(4));

      // Test search filtering
      controller.openRouterSearchController.text = 'gemini';
      expect(controller.filteredModels.length, equals(1));
      expect(controller.filteredModels.first, equals('google/gemini-2.0-flash-001'));
    });

    test('OpenRouter invalid key displays 401 message honestly', () async {
      aiService.setDio(Dio()..httpClientAdapter = TestHttpAdapter((options) async {
        if (options.path.contains('/auth/key')) {
          return TestHttpAdapter.json({
            'error': {'message': 'Invalid API key', 'code': 401}
          }, 401);
        }
        return TestHttpAdapter.json({}, 404);
      }));

      final controller = OnboardingController();
      Get.put(controller);
      controller.selectedAiProvider.value = AiProvider.openRouter;
      controller.openRouterApiKeyController.text = 'sk-or-v1-invalid-bad-key';

      await controller.testAiConnection();

      expect(controller.aiTestSuccess.value, isFalse);
      expect(controller.aiErrorMessage.value, contains('401'));
      expect(controller.aiErrorMessage.value, contains('invalid'));
    });

    test('OpenRouter offline displays network connection error', () async {
      aiService.setDio(Dio()..httpClientAdapter = TestHttpAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: 'Network unreachable',
        );
      }));

      final controller = OnboardingController();
      Get.put(controller);
      controller.selectedAiProvider.value = AiProvider.openRouter;
      controller.openRouterApiKeyController.text = 'sk-or-v1-test-key';

      await controller.testAiConnection();

      expect(controller.aiTestSuccess.value, isFalse);
      expect(controller.aiErrorMessage.value,
          contains('check your internet connection'));
    });

    test('Strict validation blocks navigation when AI provider is unconfigured, and requires successful connection & model inference',
        () async {
      final controller = OnboardingController();
      Get.put(controller);

      controller.currentStep.value = 2;
      controller.selectedModel.value = null;
      controller.aiTestSuccess.value = null;
      controller.inferenceTestSuccess.value = null;

      // Verification: Setup is not complete
      expect(controller.isAiSetupComplete, isFalse);

      // Attempt to advance without AI setup
      await controller.goToNextStep();

      // Navigation is strictly blocked: step remains at 2
      expect(controller.currentStep.value, equals(2));
      expect(controller.aiErrorMessage.value, isNotNull);

      // Configure Ollama and test
      controller.selectedAiProvider.value = AiProvider.ollama;
      controller.selectedModel.value = 'llama3.2';
      controller.inferenceTestSuccess.value = true;

      expect(controller.isAiSetupComplete, isTrue);
      await controller.goToNextStep();

      // Successfully advances to Step 4 (Setup Complete)
      expect(controller.currentStep.value, equals(3));
    });
  });

  group('Complete Wizard Lifecycle & Full Persistence Tests', () {
    testWidgets('Full multi-step wizard execution completes and launches Home',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppRoutes.onboarding,
          getPages: [
            GetPage(
              name: AppRoutes.onboarding,
              page: () => const OnboardingView(),
              binding: OnboardingBinding(),
            ),
            GetPage(
              name: AppRoutes.home,
              page: () => const Scaffold(body: Text('Home Dashboard')),
            ),
          ],
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      final controller = Get.find<OnboardingController>();

      // Step 1: Welcome
      expect(controller.currentStep.value, equals(0));
      expect(find.text('Welcome to DuTalk'), findsOneWidget);
      await tester.ensureVisible(find.text('Get Started'));
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      // Step 2: Personal Information
      expect(controller.currentStep.value, equals(1));
      controller.fullNameController.text = 'Sophia Alva';
      controller.emailController.text = 'sophia.alva@example.com';
      controller.phoneController.text = '+15551234567';
      controller.programmeController.text = 'B.Tech Information Technology';
      controller.semesterController.text = '4';
      controller.batchController.text = '2023-2027';
      controller.enrollmentNoController.text = '23010101088';
      controller.rollNoController.text = '88';
      await tester.pump();

      expect(controller.avatarInitials.value, equals('SA'));

      await tester.ensureVisible(find.text('Continue to AI Setup'));
      await tester.tap(find.text('Continue to AI Setup'));
      await tester.pumpAndSettle();

      // Step 3: AI Configuration
      expect(controller.currentStep.value, equals(2));
      expect(find.text('Skip for Now'), findsNothing);

      // Configure Ollama and test connection
      controller.selectedAiProvider.value = AiProvider.ollama;
      controller.selectedModel.value = 'llama3.2';
      controller.inferenceTestSuccess.value = true;
      await tester.pumpAndSettle();

      expect(controller.isAiSetupComplete, isTrue);
      await tester.ensureVisible(find.text('Continue to Review'));
      await tester.tap(find.text('Continue to Review'));
      await tester.pumpAndSettle();

      // Step 4: Setup Complete
      expect(controller.currentStep.value, equals(3));
      expect(find.text('Welcome aboard, Sophia Alva!'), findsOneWidget);
      expect(find.text('Student Information'), findsNothing);

      await tester.ensureVisible(find.text('Start Practicing'));
      await tester.runAsync(() async {
        await controller.finishOnboarding();
      });
      await tester.pumpAndSettle();

      // Verify route replaced to Home
      expect(Get.currentRoute, equals(AppRoutes.home));
      expect(find.text('Home Dashboard'), findsOneWidget);

      // Verify profile is persisted in SQLite
      final savedProfile =
          await tester.runAsync(() => appDatabase.userProfileDao.getProfile());
      expect(savedProfile?.fullName, equals('Sophia Alva'));
      expect(savedProfile?.enrollmentNo, equals('23010101088'));
      expect(savedProfile?.initials, equals('SA'));

      // Verify onboarding_completed flag is true and draft step is cleaned up
      final flag = await tester.runAsync(
          () => appDatabase.appSettingsDao.getSetting('onboarding_completed'));
      expect(flag, equals('true'));
      final draft = await tester.runAsync(() =>
          appDatabase.appSettingsDao.getSetting('onboarding_current_step'));
      expect(draft, isNull);
    });

    test('Profile editing after onboarding updates SQLite and initials', () async {
      final profileController = ProfileController();
      Get.put(profileController);

      const initialProfile = ProfileModel(
        fullName: 'Marcus Aurelius',
        programme: 'Philosophy',
        enrollmentNo: '1001',
        semester: '1',
        batch: '2026',
        rollNo: '1',
        email: 'marcus@example.com',
      );
      await profileController.updateProfile(initialProfile);

      expect(profileController.fullName, equals('Marcus Aurelius'));
      expect(profileController.initials, equals('MA'));

      // Update name
      final updated = initialProfile.copyWith(fullName: 'Marcus Antoninus Aurelius');
      await profileController.updateProfile(updated);

      expect(profileController.fullName, equals('Marcus Antoninus Aurelius'));
      // First letter of first word (M) and last word (A)
      expect(profileController.initials, equals('MA'));

      final fromDb = await appDatabase.userProfileDao.getProfile();
      expect(fromDb?.fullName, equals('Marcus Antoninus Aurelius'));
    });

    test('API key security: obfuscated and never stored in plain text', () {
      const plainKey = 'sk-or-v1-9876543210supersecretopenrouterkey';
      aiService.setOpenRouterApiKey(plainKey);

      // Encrypted representation via SecureStorageUtil
      final encrypted = SecureStorageUtil.encrypt(plainKey);
      expect(encrypted, isNot(equals(plainKey)));
      expect(encrypted, isNot(contains('supersecret')));

      // Decryption restores original key in memory
      expect(SecureStorageUtil.decrypt(encrypted), equals(plainKey));

      // Ollama requires no API key
      aiService.setActiveProvider(AiProvider.ollama);
      expect(AiProvider.ollama.requiresApiKey, isFalse);
    });

    test('End-to-end data integration: profile, AI settings, and session sync persistently across restarts', () async {
      final profileController = ProfileController();
      Get.put(profileController);
      final settingsController = SettingsController();
      Get.put(settingsController);
      final sessionController = SessionController();
      Get.put(sessionController);

      final controller = OnboardingController();
      Get.put(controller);

      // 1. Enter student academic profile with user name and enrollment
      controller.fullNameController.text = 'Prashant Vala';
      controller.emailController.text = 'prashant.vala@darshan.ac.in';
      controller.phoneController.text = '+91 9876543210';
      controller.programmeController.text = 'B.Tech Information Technology';
      controller.semesterController.text = '8';
      controller.batchController.text = '2022-2026';
      controller.rollNoController.text = '42';
      controller.enrollmentNoController.text = '24010101294';

      // 2. Select OpenRouter and provide API key and selected model
      controller.selectedAiProvider.value = AiProvider.openRouter;
      controller.openRouterApiKeyController.text = 'sk-or-v1-abcdef1234567890';
      controller.selectedModel.value = 'anthropic/claude-3.5-sonnet';

      // 3. Complete onboarding
      await controller.finishOnboarding();

      // Verify SQLite persistence in userProfileDao
      final savedProfile = await appDatabase.userProfileDao.getProfile();
      expect(savedProfile, isNotNull);
      expect(savedProfile!.fullName, equals('Prashant Vala'));
      expect(savedProfile.enrollmentNo, equals('24010101294'));
      expect(savedProfile.programme, equals('B.Tech Information Technology'));
      expect(savedProfile.initials, equals('PV'));

      // Verify ProfileController was updated and not sanitized to "Student User"
      expect(profileController.fullName, equals('Prashant Vala'));
      expect(profileController.initials, equals('PV'));
      expect(profileController.enrollmentNo, equals('24010101294'));

      // Verify AiService received onboarding configuration
      expect(aiService.activeProvider.value, equals(AiProvider.openRouter));
      expect(aiService.openRouterModel.value, equals('anthropic/claude-3.5-sonnet'));
      expect(aiService.openRouterApiKey.value, equals('sk-or-v1-abcdef1234567890'));

      // Verify AppSettingsDao has persisted AI settings & onboarding completed flag
      final savedProvider = await appDatabase.appSettingsDao.getSetting('ai_active_provider');
      expect(savedProvider, equals('openRouter'));
      final savedModel = await appDatabase.appSettingsDao.getSetting('ai_openrouter_model');
      expect(savedModel, equals('anthropic/claude-3.5-sonnet'));
      final encryptedKey = await appDatabase.appSettingsDao.getSetting('ai_openrouter_api_key_enc');
      expect(encryptedKey, isNotNull);
      expect(SecureStorageUtil.decrypt(encryptedKey!), equals('sk-or-v1-abcdef1234567890'));
      final onboardingFlag = await appDatabase.appSettingsDao.getSetting('onboarding_completed');
      expect(onboardingFlag, equals('true'));

      // Verify SettingsController reflects the model and provider
      expect(settingsController.openRouterModelController.text, equals('anthropic/claude-3.5-sonnet'));
      expect(settingsController.activeAiProvider.value, equals(AiProvider.openRouter));

      // Verify SessionController synced the student's programme/degree
      expect(sessionController.selectedEducation.value, equals('B.Tech Information Technology'));

      // Verify ProfileController reload from database does NOT overwrite or sanitize
      await profileController.loadProfileFromDatabase();
      expect(profileController.fullName, equals('Prashant Vala'));
      expect(profileController.initials, equals('PV'));

      // --- 4. Simulate App Restart ---
      Get.reset();
      Get.put<AppDatabaseService>(dbService, permanent: true);

      // Re-initialize fresh AiService directly from database
      final restartedAiService = AiService();
      Get.put<AiService>(restartedAiService, permanent: true);
      await restartedAiService.loadSettingsFromDatabase(forceInTest: true);

      // Verify restarted AiService uses the saved onboarding configuration rather than defaults
      expect(restartedAiService.activeProvider.value, equals(AiProvider.openRouter));
      expect(restartedAiService.openRouterModel.value, equals('anthropic/claude-3.5-sonnet'));
      expect(restartedAiService.openRouterApiKey.value, equals('sk-or-v1-abcdef1234567890'));
      expect(restartedAiService.currentModel, equals('anthropic/claude-3.5-sonnet'));
      expect(restartedAiService.currentApiKey, equals('sk-or-v1-abcdef1234567890'));

      // Re-initialize ProfileController
      final restartedProfileController = ProfileController();
      Get.put(restartedProfileController);
      await restartedProfileController.loadProfileFromDatabase();
      expect(restartedProfileController.fullName, equals('Prashant Vala'));
      expect(restartedProfileController.enrollmentNo, equals('24010101294'));
      expect(restartedProfileController.programme, equals('B.Tech Information Technology'));
      expect(restartedProfileController.initials, equals('PV'));

      // Re-initialize SettingsController
      final restartedSettingsController = SettingsController();
      Get.put(restartedSettingsController);
      expect(restartedSettingsController.activeAiProvider.value, equals(AiProvider.openRouter));
      expect(restartedSettingsController.openRouterModelController.text, equals('anthropic/claude-3.5-sonnet'));
      expect(restartedSettingsController.openRouterApiKeyController.text, equals('sk-or-v1-abcdef1234567890'));

      // Re-initialize SessionController
      final restartedSessionController = SessionController();
      Get.put(restartedSessionController);
      expect(restartedSessionController.selectedEducation.value, equals('B.Tech Information Technology'));

      // Verify SplashController bypasses onboarding on restart and goes directly to Home (no duplicate setup)
      final splashController = SplashController();
      final destination = await splashController.checkOnboardingAndNavigate();
      expect(destination, equals(AppRoutes.home));
    });

    testWidgets('Theme toggle and window resize responsive behavior', (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppRoutes.onboarding,
          getPages: AppPages.routes,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingView), findsOneWidget);

      // Toggle Theme
      final themeButton = find.byTooltip('Switch to Dark Mode');
      expect(themeButton, findsOneWidget);
      await tester.tap(themeButton);
      await tester.pumpAndSettle();

      // Resize window to narrow width
      tester.view.physicalSize = const Size(600, 500);
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Full-screen mode occupies 100% of window without 740px constraint across resolutions',
        (tester) async {
      // 1. Full HD (1920x1080) desktop window
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppRoutes.onboarding,
          getPages: [
            GetPage(
              name: AppRoutes.onboarding,
              page: () => const OnboardingView(),
              binding: OnboardingBinding(),
            ),
            GetPage(
              name: AppRoutes.home,
              page: () => const Scaffold(body: Text('Home Dashboard')),
            ),
          ],
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      // PageView occupies 100% of the window width
      final pageViewFinder = find.byType(PageView);
      expect(pageViewFinder, findsOneWidget);
      final renderBox = tester.renderObject<RenderBox>(pageViewFinder);
      expect(renderBox.size.width, equals(1920.0));
      // Available height is full window minus top header (56) and progress bar (~54)
      expect(renderBox.size.height, greaterThan(900.0));

      final controller = Get.find<OnboardingController>();

      // Navigate to Step 2
      await tester.ensureVisible(find.text('Get Started'));
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      expect(controller.currentStep.value, equals(1));
      expect(tester.takeException(), isNull);

      // Navigate to Step 3
      controller.fullNameController.text = 'David Lee';
      controller.emailController.text = 'david@example.com';
      controller.programmeController.text = 'B.Tech IT';
      controller.semesterController.text = '5';
      controller.batchController.text = '2022-2026';
      controller.enrollmentNoController.text = '22010101001';
      controller.rollNoController.text = '12';
      await tester.pump();

      await tester.ensureVisible(find.text('Continue to AI Setup'));
      await tester.tap(find.text('Continue to AI Setup'));
      await tester.pumpAndSettle();
      expect(controller.currentStep.value, equals(2));
      expect(tester.takeException(), isNull);

      // Navigate to Step 4 with verified AI configuration
      expect(find.text('Skip for Now'), findsNothing);
      controller.selectedAiProvider.value = AiProvider.ollama;
      controller.selectedModel.value = 'llama3.2';
      controller.inferenceTestSuccess.value = true;
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Continue to Review'));
      await tester.tap(find.text('Continue to Review'));
      await tester.pumpAndSettle();
      expect(controller.currentStep.value, equals(3));
      expect(tester.takeException(), isNull);

      // 2. Resize to compact window (1024x700)
      tester.view.physicalSize = const Size(1024, 700);
      await tester.pumpAndSettle();
      expect(tester.renderObject<RenderBox>(pageViewFinder).size.width, equals(1024.0));
      expect(tester.takeException(), isNull);

      // 3. Resize to minimal desktop size (800x600)
      tester.view.physicalSize = const Size(800, 600);
      await tester.pumpAndSettle();
      expect(tester.renderObject<RenderBox>(pageViewFinder).size.width, equals(800.0));
      expect(tester.takeException(), isNull);

      // Finish to ensure SQLite draft transaction completes cleanly
      await tester.ensureVisible(find.text('Start Practicing'));
      await tester.runAsync(() async {
        await controller.finishOnboarding();
      });
      await tester.pumpAndSettle();
    });

    testWidgets(
        'Step 3: Ollama and OpenRouter cards have identical dimensions and note is absent',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final controller = OnboardingController();
      Get.put(controller);
      if (controller.restoreProgressFuture != null) {
        final f = controller.restoreProgressFuture;
        if (f != null) await tester.runAsync(() => f);
      }
      controller.currentStep.value = 2; // Step 3: AI Provider

      await tester.pumpWidget(
        GetMaterialApp(
          home: const Scaffold(body: Step3AiProvider()),
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      // Note banner should be completely removed
      expect(find.textContaining('Note: AI provider setup is optional'),
          findsNothing);

      // Both cards are present
      expect(find.text('Ollama'), findsOneWidget);
      expect(find.text('OpenRouter'), findsOneWidget);

      final ollamaFinder = find.ancestor(
        of: find.text('Ollama'),
        matching: find.byType(AnimatedContainer),
      );
      final openRouterFinder = find.ancestor(
        of: find.text('OpenRouter'),
        matching: find.byType(AnimatedContainer),
      );

      final ollamaSize = tester.getSize(ollamaFinder.first);
      final openRouterSize = tester.getSize(openRouterFinder.first);

      // Exact height and width match between both cards
      expect(ollamaSize.height, equals(openRouterSize.height));
      expect(ollamaSize.width, equals(openRouterSize.width));
      expect(ollamaSize.height, greaterThanOrEqualTo(144.0));
    });

    testWidgets(
        'Step 2: Personal info header (avatar & student profile text) is removed for compact layout',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final controller = OnboardingController();
      Get.put(controller);
      if (controller.restoreProgressFuture != null) {
        final f = controller.restoreProgressFuture;
        if (f != null) await tester.runAsync(() => f);
      }
      controller.currentStep.value = 1; // Step 2: Personal Info

      await tester.pumpWidget(
        GetMaterialApp(
          home: const Scaffold(body: Step2PersonalInfo()),
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      // Header and avatar should NOT be in Step 2 anymore
      expect(find.text('Student Academic Profile'), findsNothing);
      expect(find.text('Please fill in your academic details. You can update these anytime in your Profile.'), findsNothing);

      // Form fields should be immediately visible and accessible
      expect(find.text('Full Name *'), findsOneWidget);
      expect(find.text('Email Address *'), findsOneWidget);
      expect(find.text('Enrollment Number *'), findsOneWidget);
    });

    testWidgets(
        'Step 1: Welcome logo is rendered full size (96x96) without outer border container',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        GetMaterialApp(
          home: const Scaffold(body: Step1Welcome()),
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      final logoFinder = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'assets/app_logo/logo.png',
      );

      expect(logoFinder, findsOneWidget);
      final logoSize = tester.getSize(logoFinder);
      expect(logoSize.width, equals(96.0));
      expect(logoSize.height, equals(96.0));
    });

    testWidgets(
        'Step 4: Setup complete summary card is removed for clean centered completion screen',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final controller = OnboardingController();
      Get.put(controller);
      if (controller.restoreProgressFuture != null) {
        final f = controller.restoreProgressFuture;
        if (f != null) await tester.runAsync(() => f);
      }
      controller.currentStep.value = 3; // Step 4: Setup Complete
      controller.fullNameController.text = 'Prashant Vala';

      await tester.pumpWidget(
        GetMaterialApp(
          home: const Scaffold(body: Step4SetupComplete()),
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      // Summary card sections must NOT be rendered
      expect(find.text('Student Information'), findsNothing);
      expect(find.text('AI Intelligence Configuration'), findsNothing);

      // Personalized greeting and action buttons are present and centered
      expect(find.text('Welcome aboard, Prashant Vala!'), findsOneWidget);
      expect(find.text('Start Practicing'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
    });

    testWidgets(
        'Step 3: Ollama shows PC tier recommended models (Low-end Qwen3.5 4B, Mid-range Qwen3.5 9B, High-end Qwen3.5 27B)',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final controller = OnboardingController();
      Get.put(controller);
      if (controller.restoreProgressFuture != null) {
        final f = controller.restoreProgressFuture;
        if (f != null) await tester.runAsync(() => f);
      }
      controller.currentStep.value = 2; // Step 3: AI Provider
      controller.selectedAiProvider.value = AiProvider.ollama;

      await tester.pumpWidget(
        GetMaterialApp(
          home: const Scaffold(body: Step3AiProvider()),
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      // Tier badges
      expect(find.text('Low-end PC'), findsOneWidget);
      expect(find.text('Mid-range PC'), findsOneWidget);
      expect(find.text('High-end PC'), findsOneWidget);

      // Model names
      expect(find.text('Qwen3.5 4B'), findsOneWidget);
      expect(find.text('Qwen3.5 9B'), findsOneWidget);
      expect(find.text('Qwen3.5 27B'), findsOneWidget);

      // Previous models should no longer be in the chips
      expect(find.text('llama3.2:1b'), findsNothing);
      expect(find.text('qwen2.5:3b'), findsNothing);
      expect(find.text('mistral:7b'), findsNothing);

      // Section 3 subtitle swapped to "Recommended Conversational Models for DuTalk:"
      // and redundant subtitle removed
      expect(find.text('Choose a recommended model below or enter any model from the official Ollama library.'), findsNothing);
      expect(find.text('Recommended Conversational Models for DuTalk:'), findsOneWidget);

      // Add circle icon (+) removed from chips
      expect(find.byIcon(Icons.add_circle_outline_rounded), findsNothing);

      // Footer requirement message removed from bottom bar
      expect(find.text('Please run and pass the Model Inference Test to verify your setup.'), findsNothing);
    });

    test('OllamaModelDetails summaryLabel outputs only name and formatted size without param size or quantization', () {
      const model = OllamaModelDetails(
        name: 'gemma3:1b',
        sizeBytes: 806354944, // 769 MB
        parameterSize: '999.89M',
        quantizationLevel: 'Q4_K_M',
      );

      expect(model.summaryLabel, equals('gemma3:1b (769 MB)'));
      expect(model.summaryLabel.contains('999.89M'), isFalse);
      expect(model.summaryLabel.contains('Q4_K_M'), isFalse);
    });

    testWidgets(
        'Step 3: OpenRouter requires both API key and model name, supports quick-pick chips',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final controller = OnboardingController();
      Get.put(controller);
      if (controller.restoreProgressFuture != null) {
        final f = controller.restoreProgressFuture;
        if (f != null) await tester.runAsync(() => f);
      }
      controller.currentStep.value = 2; // Step 3: AI Provider
      controller.setProvider(AiProvider.openRouter);

      await tester.pumpWidget(
        GetMaterialApp(
          home: const Scaffold(body: Step3AiProvider()),
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Provider Selection Header is present
      expect(find.text('Choose Your AI Intelligence Provider'), findsOneWidget);

      // Step 2: OpenRouter account guide
      expect(find.text('Create an OpenRouter Account & Get API Key'), findsOneWidget);

      // Step 3 header in OpenRouter wizard
      expect(find.text('Configure API Key & Model Name'), findsOneWidget);

      // Model name text field with default model
      expect(find.text('meta-llama/llama-3.3-70b-instruct'), findsWidgets);
      expect(controller.openRouterModelController.text,
          equals('meta-llama/llama-3.3-70b-instruct'));

      // Recommended quick-pick chips are present
      expect(find.text('Llama 3.3 70B'), findsOneWidget);
      expect(find.text('DeepSeek V3'), findsOneWidget);
      expect(find.text('Gemini 2.0 Flash'), findsOneWidget);
      expect(find.text('GPT-4o Mini'), findsOneWidget);
      expect(find.text('Llama 3.1 8B Free'), findsOneWidget);

      // Ensure visible and tap on Gemini 2.0 Flash chip
      await tester.ensureVisible(find.text('Gemini 2.0 Flash'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gemini 2.0 Flash'));
      await tester.pumpAndSettle();

      expect(controller.openRouterModelController.text,
          equals('google/gemini-2.0-flash-001'));
      expect(controller.selectedModel.value,
          equals('google/gemini-2.0-flash-001'));

      // Empty model triggers missing requirement message
      controller.openRouterApiKeyController.text = 'sk-or-v1-abcdef1234567890';
      controller.openRouterModelController.clear();
      expect(controller.missingAiRequirementMessage,
          contains('OpenRouter model name is required'));
    });
  });
}
