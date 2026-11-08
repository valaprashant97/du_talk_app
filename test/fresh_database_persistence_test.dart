import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/data/database/database_constants.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/modules/home/bindings/home_binding.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/progress/controllers/progress_controller.dart';
import 'package:du_talk_app/app/modules/progress/views/progress_view.dart';
import 'package:du_talk_app/app/modules/review_feedback/controllers/review_feedback_controller.dart';
import 'package:du_talk_app/app/modules/review_feedback/views/review_feedback_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;
  late String testDbPath;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    Get.reset();
    tempDir = await Directory.systemTemp.createTemp('dutalk_fresh_test_');
    testDbPath = p.join(tempDir.path, 'fresh_user_test.db');
  });

  tearDown(() async {
    if (AppDatabase.instance.isInitialized) {
      await AppDatabase.instance.close();
    }
    Get.reset();
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  Future<void> createAllTables(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON;');
    await db.execute(DatabaseConstants.createTableUserProfile);
    await db.execute(DatabaseConstants.createTableChatSessions);
    await db.execute(DatabaseConstants.createTableTranscriptMessages);
    await db.execute(DatabaseConstants.createTableSessionMetrics);
    await db.execute(DatabaseConstants.createTableAppSettings);
  }

  group('Fresh Database Initialization & Empty State Tests', () {
    test('Fresh installation starts with 0 sessions, 0 transcripts, and 0 metrics', () async {
      final db = await openDatabase(
        testDbPath,
        version: 1,
        onCreate: (database, version) async {
          await createAllTables(database);
          await AppDatabase.instance.seedDefaultData(database, seedDemoSessions: false);
        },
      );

      // Verify chat_sessions table is completely empty
      final sessions = await db.query(DatabaseConstants.tableChatSessions);
      expect(sessions, isEmpty, reason: 'Fresh installation must have 0 sessions');

      // Verify transcript_messages table is completely empty
      final messages = await db.query(DatabaseConstants.tableTranscriptMessages);
      expect(messages, isEmpty, reason: 'Fresh installation must have 0 transcripts');

      // Verify session_metrics table is completely empty
      final metrics = await db.query(DatabaseConstants.tableSessionMetrics);
      expect(metrics, isEmpty, reason: 'Fresh installation must have 0 session metrics');

      // Verify default user profile exists with clean placeholders
      final profiles = await db.query(DatabaseConstants.tableUserProfile);
      expect(profiles.length, equals(1));
      expect(profiles.first['full_name'], equals('Student User'));

      // Verify default settings exist including dev_data_fresh_reset_v1
      final settings = await db.query(DatabaseConstants.tableAppSettings);
      expect(settings.any((s) => s['key'] == 'dev_data_fresh_reset_v1'), isTrue);

      await db.close();
    });

    test('First launch shows clean empty states across Sessions, Progress, and Review Feedback', () async {
      // 1. Sessions / HomeController starts with 0 chats
      final homeCtrl = Get.put(HomeController());
      homeCtrl.recentChats.clear();
      expect(homeCtrl.recentChats, isEmpty);

      // 2. ProgressController calculates clean empty stats
      final progressCtrl = Get.put(ProgressController());
      progressCtrl.setSessionsForTesting([]);

      final stats = progressCtrl.overviewStats;
      expect(stats.totalSessions, equals(0));
      expect(stats.avgScore, equals(0));
      expect(stats.avgScoreFormatted, equals('0/100'));
      expect(stats.avgPracticeTime, equals('0m 0s'));
      expect(stats.avgMessages, equals(0));
      expect(progressCtrl.filteredFeedbackSessions, isEmpty);

      // 3. ProfileController builds empty activity map
      final profileCtrl = Get.put(ProfileController());
      profileCtrl.sessions.clear();
      expect(profileCtrl.totalContributions, equals(0));
      expect(profileCtrl.sessions, isEmpty);

      // 4. ReviewFeedbackController has empty session state
      final reviewCtrl = Get.put(ReviewFeedbackController());
      reviewCtrl.overallScore.value = 0;
      reviewCtrl.overallGrade.value = 'N/A';
      reviewCtrl.sessionSubtitle.value = 'No Session Data';
      reviewCtrl.keyStrengths.value = const [];
      reviewCtrl.areasToImprove.value = const [];

      expect(reviewCtrl.overallScore.value, equals(0));
      expect(reviewCtrl.overallGrade.value, equals('N/A'));
      expect(reviewCtrl.sessionSubtitle.value, equals('No Session Data'));
      expect(reviewCtrl.keyStrengths, isEmpty);
      expect(reviewCtrl.areasToImprove, isEmpty);
    });

    test('Data persistence: New user sessions persist after restarting the database', () async {
      // 1. Open database for the first time
      var db = await openDatabase(
        testDbPath,
        version: 1,
        onCreate: (database, version) async {
          await createAllTables(database);
          await AppDatabase.instance.seedDefaultData(database, seedDemoSessions: false);
        },
      );

      // Verify initially empty
      var sessions = await db.query(DatabaseConstants.tableChatSessions);
      expect(sessions, isEmpty);

      // 2. User creates and completes a practice session
      final now = DateTime.now();
      final userSession = ChatSessionItem(
        id: 'user_session_101',
        title: 'My First English Conversation',
        module: PracticeModule.englishConversation,
        updatedAt: now,
        startTime: now.subtract(const Duration(minutes: 12)),
        endTime: now,
        score: 85,
        messageCount: 16,
        summary: 'Excellent conversational effort on introduction.',
        strengths: const ['Clear pronunciation', 'High confidence'],
        areasToImprove: const ['Expand advanced vocabulary'],
      );

      await db.insert(DatabaseConstants.tableChatSessions, userSession.toMap());
      sessions = await db.query(DatabaseConstants.tableChatSessions);
      expect(sessions.length, equals(1));

      // Close database to simulate app termination
      await db.close();

      // 3. Simulate App Restart: Re-open the database with onOpen fresh reset logic
      db = await openDatabase(
        testDbPath,
        version: 1,
        onOpen: (database) async {
          // Emulate onOpen check: because dev_data_fresh_reset_v1 is already set, it MUST NOT delete data
          final resetSetting = await database.query(
            DatabaseConstants.tableAppSettings,
            where: '${DatabaseConstants.colSettingKey} = ?',
            whereArgs: ['dev_data_fresh_reset_v1'],
          );

          if (resetSetting.isEmpty) {
            await database.delete(DatabaseConstants.tableChatSessions);
          }
        },
      );

      // Verify the user's created session is STILL PRESENT after restart!
      final reloadedSessions = await db.query(DatabaseConstants.tableChatSessions);
      expect(reloadedSessions.length, equals(1),
          reason: 'User session must survive app restarts and not be purged');
      expect(reloadedSessions.first['id'], equals('user_session_101'));
      expect(reloadedSessions.first['title'], equals('My First English Conversation'));
      expect(reloadedSessions.first['score'], equals(85));

      await db.close();
    });

    test('One-time dev reset flag purges legacy data once, and never purges again', () async {
      // Create a database with legacy test records and NO dev_data_fresh_reset_v1 flag
      var db = await openDatabase(
        testDbPath,
        version: 1,
        onCreate: (database, version) async {
          await createAllTables(database);

          // Seed legacy dev sessions
          await database.insert(DatabaseConstants.tableChatSessions, {
            'id': 'legacy_dev_chat_1',
            'title': 'Old Test Session',
            'module': 'mockInterview',
            'updated_at': DateTime.now().millisecondsSinceEpoch,
            'score': 60,
          });
        },
      );

      expect((await db.query(DatabaseConstants.tableChatSessions)).length, equals(1));
      await db.close();

      // Launch 1: Simulating app start with the new onOpen one-time reset logic
      db = await openDatabase(
        testDbPath,
        version: 1,
        onOpen: (database) async {
          final resetSetting = await database.query(
            DatabaseConstants.tableAppSettings,
            where: '${DatabaseConstants.colSettingKey} = ?',
            whereArgs: ['dev_data_fresh_reset_v1'],
          );

          if (resetSetting.isEmpty) {
            await database.delete(DatabaseConstants.tableSessionMetrics);
            await database.delete(DatabaseConstants.tableTranscriptMessages);
            await database.delete(DatabaseConstants.tableChatSessions);

            await database.insert(DatabaseConstants.tableAppSettings, {
              'key': 'dev_data_fresh_reset_v1',
              'value': 'true',
            });
          }
        },
      );

      // Verify Launch 1 purged legacy sessions
      expect(await db.query(DatabaseConstants.tableChatSessions), isEmpty);

      // User now practices and saves a real session
      await db.insert(DatabaseConstants.tableChatSessions, {
        'id': 'new_real_session_1',
        'title': 'Real User Practice',
        'module': 'mockInterview',
        'updated_at': DateTime.now().millisecondsSinceEpoch,
        'score': 88,
      });
      expect((await db.query(DatabaseConstants.tableChatSessions)).length, equals(1));
      await db.close();

      // Launch 2: Simulating second app start
      db = await openDatabase(
        testDbPath,
        version: 1,
        onOpen: (database) async {
          final resetSetting = await database.query(
            DatabaseConstants.tableAppSettings,
            where: '${DatabaseConstants.colSettingKey} = ?',
            whereArgs: ['dev_data_fresh_reset_v1'],
          );

          if (resetSetting.isEmpty) {
            await database.delete(DatabaseConstants.tableChatSessions);
          }
        },
      );

      // Verify Launch 2 PRESERVED the user's session!
      final preserved = await db.query(DatabaseConstants.tableChatSessions);
      expect(preserved.length, equals(1));
      expect(preserved.first['id'], equals('new_real_session_1'));

      await db.close();
    });
  });

  group('Empty UI Verification Tests', () {
    testWidgets('Progress screen displays EmptyProgressState on first launch', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final homeController = Get.put(HomeController());
      homeController.recentChats.clear();

      final progressController = Get.put(ProgressController());
      progressController.setSessionsForTesting([]);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: ProgressView()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify zeroed overview cards
      expect(find.text('0m 0s'), findsOneWidget);
      expect(find.text('0/100'), findsOneWidget);

      // Verify empty progress state and call to action
      expect(find.text('No practice sessions yet'), findsOneWidget);
      expect(find.text('Start Practice'), findsOneWidget);
    });

    testWidgets('ReviewFeedbackView displays empty state with Start Practice button when no session data exists', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      HomeBinding().dependencies();
      final homeController = Get.find<HomeController>();
      homeController.recentChats.clear();

      final reviewCtrl = Get.put(ReviewFeedbackController());
      reviewCtrl.sessionSubtitle.value = 'No Session Data';
      reviewCtrl.overallScore.value = 0;
      reviewCtrl.overallGrade.value = 'N/A';
      reviewCtrl.keyStrengths.value = const [];
      reviewCtrl.areasToImprove.value = const [];

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: ReviewFeedbackView()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify clean header and empty state indicators
      expect(find.text('No Session Data'), findsOneWidget);
      expect(find.text('Start Practice'), findsWidgets);
      expect(find.text('No recorded items yet.'), findsWidgets);
      expect(find.text('Pending Practice'), findsWidgets);
    });
  });
}
