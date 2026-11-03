import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/data/database/app_database_service.dart';
import 'package:du_talk_app/app/data/database/daos/session_metrics_dao.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/data/models/profile_model.dart';
import 'package:du_talk_app/app/data/models/transcript_message.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/progress/controllers/progress_controller.dart';
import 'package:du_talk_app/app/modules/review_feedback/controllers/review_feedback_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Initialize SQLite FFI for the test runner environment
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late AppDatabase appDatabase;
  late AppDatabaseService dbService;

  setUp(() async {
    Get.reset();
    appDatabase = AppDatabase.instance;
    // Close any previous open database
    await appDatabase.close();

    // Initialize fresh in-memory database with tables and default seeds
    await appDatabase.init(inMemory: true);

    dbService = AppDatabaseService();
    Get.put<AppDatabaseService>(dbService, permanent: true);
  });

  tearDown(() async {
    Get.reset();
    await appDatabase.close();
  });

  group('SQLite Database Lifecycle & Default Seeding Tests', () {
    test('Initializes tables and seeds default student profile', () async {
      expect(appDatabase.isInitialized, isTrue);

      final profile = await appDatabase.userProfileDao.getProfile();
      expect(profile, isNotNull);
      expect(profile!.fullName, equals('Vala Prashant maheshbhai'));
      expect(profile.programme, equals('B. Tech (CSE)'));
      expect(profile.enrollmentNo, equals('24010101294'));
      expect(profile.semester, equals('5'));
      expect(profile.batch, equals('A13'));
      expect(profile.rollNo, equals('315'));
      expect(profile.email, equals('24010101294@darshan.ac.in'));
      expect(profile.phoneNumber, equals('+91 98765 43210'));
      expect(profile.initials, equals('VP'));
    });

    test('Seeds default chat sessions and transcripts', () async {
      final sessions = await appDatabase.chatSessionDao.getAllSessions();
      expect(sessions.length, equals(5));

      final firstSession = sessions.firstWhere((s) => s.id == 'chat_1');
      expect(firstSession.title, equals('Flutter Developer Interview'));
      expect(firstSession.module, equals(PracticeModule.mockInterview));

      // Verify transcripts seeded for chat_1
      final messages = await appDatabase.transcriptMessageDao
          .getMessagesBySessionId('chat_1');
      expect(messages.length, equals(5));
      expect(messages.first.isAi, isTrue);
      expect(messages.first.senderName, equals('DuTalk AI'));
      expect(messages[1].isAi, isFalse);
      expect(messages[1].senderName, equals('You'));
    });

    test('Seeds default app settings', () async {
      final theme = await appDatabase.appSettingsDao.getSetting('theme_mode');
      expect(theme, equals('system'));

      final gender =
          await appDatabase.appSettingsDao.getSetting('tts_voice_gender');
      expect(gender, equals('male'));

      final speed =
          await appDatabase.appSettingsDao.getDouble('tts_speech_speed');
      expect(speed, equals(1.0));
    });
  });

  group('UserProfileDao CRUD Operations', () {
    test('Updates student profile and persists to SQLite', () async {
      const updated = ProfileModel(
        fullName: 'Prashant Vala',
        programme: 'M. Tech (AI & DS)',
        enrollmentNo: '24010109999',
        semester: '1',
        batch: 'B01',
        rollNo: '101',
        email: 'prashant.mtech@darshan.ac.in',
        phoneNumber: '+91 99999 88888',
      );

      final rowsAffected =
          await appDatabase.userProfileDao.insertOrUpdateProfile(updated);
      expect(rowsAffected, greaterThan(0));

      final retrieved = await appDatabase.userProfileDao.getProfile();
      expect(retrieved, isNotNull);
      expect(retrieved!.fullName, equals('Prashant Vala'));
      expect(retrieved.programme, equals('M. Tech (AI & DS)'));
      expect(retrieved.enrollmentNo, equals('24010109999'));
      expect(retrieved.semester, equals('1'));
      expect(retrieved.batch, equals('B01'));
      expect(retrieved.rollNo, equals('101'));
      expect(retrieved.email, equals('prashant.mtech@darshan.ac.in'));
      expect(retrieved.phoneNumber, equals('+91 99999 88888'));
    });

    test('Deletes profile and handles empty query', () async {
      await appDatabase.userProfileDao.deleteProfile();
      final profile = await appDatabase.userProfileDao.getProfile();
      expect(profile, isNull);

      // AppDatabaseService.getProfile() returns fallback if null
      final fallback = await dbService.getProfile();
      expect(fallback.fullName, equals('Vala Prashant maheshbhai'));
      expect(fallback.email, equals('24010101294@darshan.ac.in'));
      expect(fallback.phoneNumber, equals('+91 98765 43210'));
    });
  });

  group('ChatSessionDao CRUD & Query Operations', () {
    test('Inserts, retrieves by ID, and counts chat sessions', () async {
      final initialCount = await appDatabase.chatSessionDao.countSessions();

      final newSession = ChatSessionItem(
        id: 'test_session_101',
        title: 'Senior Architect Interview',
        module: PracticeModule.mockInterview,
        updatedAt: DateTime.now(),
        score: 92,
        messageCount: 25,
        summary: 'Outstanding system design insight.',
        strengths: const ['Clean architecture', 'Microservices'],
        areasToImprove: const ['Latency trade-offs'],
      );

      await appDatabase.chatSessionDao.insertSession(newSession);

      final newCount = await appDatabase.chatSessionDao.countSessions();
      expect(newCount, equals(initialCount + 1));

      final retrieved =
          await appDatabase.chatSessionDao.getSessionById('test_session_101');
      expect(retrieved, isNotNull);
      expect(retrieved!.id, equals('test_session_101'));
      expect(retrieved.title, equals('Senior Architect Interview'));
      expect(retrieved.score, equals(92));
      expect(retrieved.strengths?.length, equals(2));
      expect(retrieved.areasToImprove?.length, equals(1));
    });

    test('Filters sessions by module and search query', () async {
      final interviewSessions = await appDatabase.chatSessionDao
          .getAllSessions(module: PracticeModule.mockInterview);
      for (final s in interviewSessions) {
        expect(s.module, equals(PracticeModule.mockInterview));
      }

      final englishSessions = await appDatabase.chatSessionDao
          .getAllSessions(module: PracticeModule.englishConversation);
      for (final s in englishSessions) {
        expect(s.module, equals(PracticeModule.englishConversation));
      }

      final searchResults = await appDatabase.chatSessionDao
          .getAllSessions(searchQuery: 'Flutter');
      expect(searchResults.isNotEmpty, isTrue);
      expect(searchResults.first.title.contains('Flutter'), isTrue);
    });

    test('Renames chat session and updates timestamp', () async {
      const newTitle = 'Updated Flutter Architecture Interview';
      final updateTime = DateTime.now().add(const Duration(seconds: 1));

      final count = await appDatabase.chatSessionDao.renameSession(
        'chat_1',
        newTitle,
        updatedAt: updateTime,
      );
      expect(count, equals(1));

      final updated =
          await appDatabase.chatSessionDao.getSessionById('chat_1');
      expect(updated, isNotNull);
      expect(updated!.title, equals(newTitle));
      expect(updated.updatedAt.millisecondsSinceEpoch,
          equals(updateTime.millisecondsSinceEpoch));
    });

    test('Deletes session by ID', () async {
      final initialCount = await appDatabase.chatSessionDao.countSessions();
      final deleted = await appDatabase.chatSessionDao.deleteSession('chat_2');
      expect(deleted, equals(1));

      final afterCount = await appDatabase.chatSessionDao.countSessions();
      expect(afterCount, equals(initialCount - 1));

      final check = await appDatabase.chatSessionDao.getSessionById('chat_2');
      expect(check, isNull);
    });
  });

  group('TranscriptMessageDao & Foreign Key Cascade Operations', () {
    test('Inserts and retrieves messages preserving chronological order',
        () async {
      final messages = [
        const TranscriptMessage(
          id: 'test_m1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'What is your background?',
          timestamp: '11:00 AM',
        ),
        const TranscriptMessage(
          id: 'test_m2',
          isAi: false,
          senderName: 'You',
          text: 'I am a mobile developer.',
          timestamp: '11:01 AM',
        ),
      ];

      await appDatabase.transcriptMessageDao
          .insertMessages('chat_3', messages);

      final retrieved = await appDatabase.transcriptMessageDao
          .getMessagesBySessionId('chat_3');
      expect(retrieved.length, equals(2));
      expect(retrieved[0].id, equals('test_m1'));
      expect(retrieved[0].text, equals('What is your background?'));
      expect(retrieved[1].id, equals('test_m2'));
      expect(retrieved[1].text, equals('I am a mobile developer.'));
    });

    test('Cascade deletes transcript messages when parent chat session is deleted',
        () async {
      // chat_1 has 5 seeded messages
      final preCount = await appDatabase.transcriptMessageDao
          .countMessagesBySessionId('chat_1');
      expect(preCount, equals(5));

      // Delete parent chat session
      await appDatabase.chatSessionDao.deleteSession('chat_1');

      // Verify foreign key ON DELETE CASCADE cleaned up transcript messages
      final postCount = await appDatabase.transcriptMessageDao
          .countMessagesBySessionId('chat_1');
      expect(postCount, equals(0));

      final messages = await appDatabase.transcriptMessageDao
          .getMessagesBySessionId('chat_1');
      expect(messages, isEmpty);
    });
  });

  group('SessionMetricsDao & Foreign Key Cascade Operations', () {
    test('Saves, retrieves, and replaces session metrics', () async {
      final metrics = [
        const SessionMetricItem(
          sessionId: 'chat_4',
          title: 'Speaking Fluency',
          score: 85,
          iconCodePoint: 0xe84f,
          status: 'Strong',
        ),
        const SessionMetricItem(
          sessionId: 'chat_4',
          title: 'Vocabulary Richness',
          score: 90,
          iconCodePoint: 0xe84f,
          status: 'Excellent',
        ),
      ];

      await appDatabase.sessionMetricsDao.saveMetrics('chat_4', metrics);

      final retrieved =
          await appDatabase.sessionMetricsDao.getMetricsBySessionId('chat_4');
      expect(retrieved.length, equals(2));
      expect(retrieved[0].title, equals('Speaking Fluency'));
      expect(retrieved[0].score, equals(85));
      expect(retrieved[0].status, equals('Strong'));
      expect(retrieved[1].title, equals('Vocabulary Richness'));
      expect(retrieved[1].score, equals(90));
    });

    test('Cascade deletes session metrics when parent chat session is deleted',
        () async {
      final metrics = [
        const SessionMetricItem(
          sessionId: 'chat_5',
          title: 'Technical Design',
          score: 88,
          status: 'Strong',
        ),
      ];
      await appDatabase.sessionMetricsDao.saveMetrics('chat_5', metrics);

      final preCount =
          await appDatabase.sessionMetricsDao.getMetricsBySessionId('chat_5');
      expect(preCount.length, equals(1));

      // Delete parent chat session
      await appDatabase.chatSessionDao.deleteSession('chat_5');

      // Verify cascade deleted the metrics
      final postCount =
          await appDatabase.sessionMetricsDao.getMetricsBySessionId('chat_5');
      expect(postCount, isEmpty);
    });
  });

  group('AppSettingsDao Key-Value Operations', () {
    test('Handles string, boolean, integer, and double settings', () async {
      final dao = appDatabase.appSettingsDao;

      // String
      await dao.setSetting('custom_key', 'custom_value');
      expect(await dao.getSetting('custom_key'), equals('custom_value'));

      // Boolean
      await dao.setBool('sound_enabled', true);
      expect(await dao.getBool('sound_enabled'), isTrue);
      await dao.setBool('sound_enabled', false);
      expect(await dao.getBool('sound_enabled'), isFalse);
      expect(await dao.getBool('non_existent', defaultValue: true), isTrue);

      // Integer
      await dao.setInt('retry_count', 3);
      expect(await dao.getInt('retry_count'), equals(3));
      expect(await dao.getInt('non_existent_int', defaultValue: 10), equals(10));

      // Double
      await dao.setDouble('playback_rate', 1.25);
      expect(await dao.getDouble('playback_rate'), equals(1.25));

      // Retrieve all
      final allSettings = await dao.getAllSettings();
      expect(allSettings.containsKey('custom_key'), isTrue);
      expect(allSettings.containsKey('sound_enabled'), isTrue);
      expect(allSettings.containsKey('retry_count'), isTrue);
      expect(allSettings.containsKey('playback_rate'), isTrue);

      // Delete
      await dao.deleteSetting('custom_key');
      expect(await dao.getSetting('custom_key'), isNull);
    });
  });

  group('AppDatabaseService Composite Operations', () {
    test('saveCompleteSession atomically writes session, transcripts, and metrics',
        () async {
      final session = ChatSessionItem(
        id: 'atomic_session_1',
        title: 'Full Stack Integration Interview',
        module: PracticeModule.mockInterview,
        updatedAt: DateTime.now(),
        score: 89,
        messageCount: 2,
        summary: 'Excellent end-to-end performance.',
      );

      final messages = [
        const TranscriptMessage(
          id: 'atom_msg_1',
          isAi: true,
          senderName: 'DuTalk AI',
          text: 'Explain SQLite ACID properties.',
          timestamp: '12:00 PM',
        ),
        const TranscriptMessage(
          id: 'atom_msg_2',
          isAi: false,
          senderName: 'You',
          text: 'Atomicity, Consistency, Isolation, and Durability.',
          timestamp: '12:01 PM',
        ),
      ];

      final metrics = [
        const SessionMetricItem(
          sessionId: 'atomic_session_1',
          title: 'Database Knowledge',
          score: 95,
          status: 'Excellent',
        ),
      ];

      await dbService.saveCompleteSession(
        session: session,
        messages: messages,
        metrics: metrics,
      );

      final savedSession =
          await appDatabase.chatSessionDao.getSessionById('atomic_session_1');
      expect(savedSession, isNotNull);
      expect(savedSession!.title, equals('Full Stack Integration Interview'));

      final savedMessages = await appDatabase.transcriptMessageDao
          .getMessagesBySessionId('atomic_session_1');
      expect(savedMessages.length, equals(2));
      expect(savedMessages.first.text, equals('Explain SQLite ACID properties.'));

      final savedMetrics = await appDatabase.sessionMetricsDao
          .getMetricsBySessionId('atomic_session_1');
      expect(savedMetrics.length, equals(1));
      expect(savedMetrics.first.title, equals('Database Knowledge'));
      expect(savedMetrics.first.score, equals(95));
    });
  });

  group('Controllers Reactive Synchronization with SQLite', () {
    test('HomeController loads from SQLite, adds session, and renames session',
        () async {
      final homeController = HomeController();
      Get.put<HomeController>(homeController);

      // Force load from SQLite
      await homeController.reloadSessionsFromDatabase();
      expect(homeController.recentChats.length, equals(5));

      // Add a session
      final newChat = ChatSessionItem(
        id: 'reactive_chat_1',
        title: 'Microservices Design Mock',
        module: PracticeModule.mockInterview,
        updatedAt: DateTime.now(),
        score: 87,
        messageCount: 12,
      );
      homeController.addChatSession(newChat);
      expect(homeController.recentChats.first.id, equals('reactive_chat_1'));

      // Verify persisted to SQLite
      final inDb =
          await appDatabase.chatSessionDao.getSessionById('reactive_chat_1');
      expect(inDb, isNotNull);
      expect(inDb!.title, equals('Microservices Design Mock'));

      // Rename chat
      homeController.renameChat('reactive_chat_1', 'Distributed Systems Mock');
      expect(homeController.recentChats.first.title,
          equals('Distributed Systems Mock'));

      // Verify rename persisted to SQLite
      final renamedDb =
          await appDatabase.chatSessionDao.getSessionById('reactive_chat_1');
      expect(renamedDb!.title, equals('Distributed Systems Mock'));

      // Delete chat
      homeController.deleteChat('reactive_chat_1');
      expect(homeController.recentChats.any((c) => c.id == 'reactive_chat_1'),
          isFalse);

      final deletedDb =
          await appDatabase.chatSessionDao.getSessionById('reactive_chat_1');
      expect(deletedDb, isNull);
    });

    test('ProfileController syncs profile updates with SQLite', () async {
      final profileController = ProfileController();
      Get.put<ProfileController>(profileController);

      await profileController.reloadProfileFromDatabase();
      expect(profileController.fullName, equals('Vala Prashant maheshbhai'));
      expect(profileController.email, equals('24010101294@darshan.ac.in'));
      expect(profileController.phoneNumber, equals('+91 98765 43210'));

      // Update profile
      const updated = ProfileModel(
        fullName: 'Prashant Vala (Updated)',
        programme: 'B. Tech (CSE)',
        enrollmentNo: '24010101294',
        semester: '6',
        batch: 'A13',
        rollNo: '315',
        email: 'prashant.updated@darshan.ac.in',
        phoneNumber: '+91 91234 56789',
      );
      await profileController.updateProfile(updated);
      expect(profileController.fullName, equals('Prashant Vala (Updated)'));
      expect(profileController.semester, equals('6'));
      expect(profileController.email, equals('prashant.updated@darshan.ac.in'));
      expect(profileController.phoneNumber, equals('+91 91234 56789'));

      // Verify in SQLite
      final inDb = await appDatabase.userProfileDao.getProfile();
      expect(inDb!.fullName, equals('Prashant Vala (Updated)'));
      expect(inDb.semester, equals('6'));
      expect(inDb.email, equals('prashant.updated@darshan.ac.in'));
      expect(inDb.phoneNumber, equals('+91 91234 56789'));
    });

    test('ProgressController calculates overview statistics based on SQLite sessions',
        () async {
      final homeController = HomeController();
      Get.put<HomeController>(homeController);
      await homeController.reloadSessionsFromDatabase();

      final progressController = ProgressController();
      Get.put<ProgressController>(progressController);

      expect(progressController.allSessions.length, equals(5));

      final stats = progressController.overviewStats;
      expect(stats.totalSessions, greaterThanOrEqualTo(0));
      expect(stats.avgScore, greaterThan(0));
      expect(stats.avgScoreFormatted, isNotEmpty);
    });

    test('ReviewFeedbackController loads and persists metrics in SQLite',
        () async {
      final homeController = HomeController();
      Get.put<HomeController>(homeController);
      await homeController.reloadSessionsFromDatabase();

      final session = homeController.recentChats.first;

      final reviewController = ReviewFeedbackController();
      Get.put<ReviewFeedbackController>(reviewController);

      // Load session feedback
      reviewController.loadSessionFeedback(session);
      await reviewController.persistMetrics(session.id);

      // Verify metrics loaded
      expect(reviewController.metrics.isNotEmpty, isTrue);
      expect(reviewController.metrics.length, equals(10));

      // Verify metrics were persisted to SQLite for this session
      final dbMetrics = await appDatabase.sessionMetricsDao
          .getMetricsBySessionId(session.id);
      expect(dbMetrics.isNotEmpty, isTrue);
      expect(dbMetrics.length, equals(10));
    });
  });
}
