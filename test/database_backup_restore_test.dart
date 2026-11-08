import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/data/database/app_database_service.dart';
import 'package:du_talk_app/app/data/database/database_constants.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/data/models/profile_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late String dbPath;
  late AppDatabase appDatabase;

  Future<Database> createTestDatabase(String path) async {
    return await openDatabase(
      path,
      version: DatabaseConstants.databaseVersion,
      onConfigure: (db) async => await db.execute('PRAGMA foreign_keys = ON;'),
      onCreate: (db, version) async {
        await db.execute(DatabaseConstants.createTableUserProfile);
        await db.execute(DatabaseConstants.createTableChatSessions);
        await db.execute(DatabaseConstants.indexChatSessionsUpdatedAt);
        await db.execute(DatabaseConstants.createTableTranscriptMessages);
        await db.execute(DatabaseConstants.indexTranscriptMessagesSession);
        await db.execute(DatabaseConstants.createTableSessionMetrics);
        await db.execute(DatabaseConstants.indexSessionMetricsSession);
        await db.execute(DatabaseConstants.createTableAppSettings);
        await appDatabase.seedDefaultData(db, seedDemoSessions: false);
      },
    );
  }

  setUp(() async {
    Get.reset();
    tempDir = await Directory.systemTemp.createTemp('dutalk_db_test_');
    dbPath = p.join(tempDir.path, 'test_dutalk.db');
    appDatabase = AppDatabase.instance;
    await appDatabase.close();
  });

  tearDown(() async {
    Get.reset();
    await appDatabase.close();
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  group('Database Integrity Tests', () {
    test('PRAGMA integrity check returns true on a healthy database', () async {
      final rawDb = await createTestDatabase(dbPath);
      await appDatabase.init(customDatabase: rawDb);

      expect(appDatabase.isInitialized, isTrue);
      final isHealthy = await appDatabase.verifyIntegrity();
      expect(isHealthy, isTrue);
    });

    test('Integrity check returns false when database is not open', () async {
      await appDatabase.close();
      final isHealthy = await appDatabase.verifyIntegrity();
      expect(isHealthy, isFalse);
    });
  });

  group('Database Backup and Restore Operations', () {
    test('Backup creates an intact SQLite file on disk', () async {
      final rawDb = await createTestDatabase(dbPath);
      await appDatabase.init(customDatabase: rawDb);

      final testSession = ChatSessionItem(
        id: 'session_backup_101',
        title: 'System Design Mock',
        module: PracticeModule.mockInterview,
        updatedAt: DateTime.now(),
        score: 92,
        messageCount: 8,
        summary: 'Distributed caching strategies',
      );
      await appDatabase.chatSessionDao.insertSession(testSession);

      final backupPath = p.join(tempDir.path, 'backup_test_dutalk.db');
      final resultPath = await appDatabase.backupDatabase(targetPath: backupPath);

      expect(resultPath, isNotNull);
      expect(resultPath, equals(backupPath));
      expect(File(backupPath).existsSync(), isTrue);
      expect(File(backupPath).lengthSync(), greaterThan(0));

      // Verify that backup file itself passes PRAGMA integrity_check
      final backupDb = await openDatabase(backupPath, readOnly: true);
      final check = await backupDb.rawQuery('PRAGMA integrity_check;');
      await backupDb.close();
      expect(check.first.values.first.toString().toLowerCase(), equals('ok'));
    });

    test('Restore overwrites active database and reinstates exact previous records', () async {
      final rawDb = await createTestDatabase(dbPath);
      await appDatabase.init(customDatabase: rawDb);

      // Insert original session
      final originalSession = ChatSessionItem(
        id: 'session_original',
        title: 'Original Technical Interview',
        module: PracticeModule.mockInterview,
        updatedAt: DateTime.now(),
        score: 85,
        messageCount: 12,
        summary: 'Concurrency in Dart',
      );
      await appDatabase.chatSessionDao.insertSession(originalSession);

      // Create backup
      final backupPath = p.join(tempDir.path, 'snapshot.db');
      await appDatabase.backupDatabase(targetPath: backupPath);

      // Modify active database: delete original session, insert new one, update profile
      await appDatabase.chatSessionDao.deleteSession('session_original');
      final mutatedSession = ChatSessionItem(
        id: 'session_mutated',
        title: 'Mutated Session',
        module: PracticeModule.englishConversation,
        updatedAt: DateTime.now(),
        score: 40,
        messageCount: 2,
        summary: 'Should be overwritten by restore',
      );
      await appDatabase.chatSessionDao.insertSession(mutatedSession);
      await appDatabase.userProfileDao.insertOrUpdateProfile(
        const ProfileModel(
          fullName: 'Temporary User',
          programme: 'Unknown',
          enrollmentNo: '0000000',
          semester: '1',
          batch: 'B1',
          rollNo: '999',
        ),
      );

      // Verify mutation took effect
      final sessionBeforeRestore = await appDatabase.chatSessionDao.getSessionById('session_original');
      expect(sessionBeforeRestore, isNull);
      final mutatedExists = await appDatabase.chatSessionDao.getSessionById('session_mutated');
      expect(mutatedExists, isNotNull);

      // Execute Restore
      final restored = await appDatabase.restoreDatabase(backupPath);
      expect(restored, isTrue);
      expect(appDatabase.isInitialized, isTrue);

      // Verify that original state is restored
      final restoredSession = await appDatabase.chatSessionDao.getSessionById('session_original');
      expect(restoredSession, isNotNull);
      expect(restoredSession!.title, equals('Original Technical Interview'));
      expect(restoredSession.score, equals(85));

      // Verify that mutated session is gone
      final goneMutated = await appDatabase.chatSessionDao.getSessionById('session_mutated');
      expect(goneMutated, isNull);

      // Verify that student profile was restored
      final restoredProfile = await appDatabase.userProfileDao.getProfile();
      expect(restoredProfile?.fullName, equals('Vala Prashant maheshbhai'));
    });

    test('Restore fails cleanly when given invalid file path', () async {
      final rawDb = await createTestDatabase(dbPath);
      await appDatabase.init(customDatabase: rawDb);

      final nonExistentPath = p.join(tempDir.path, 'does_not_exist.db');
      expect(
        () async => await appDatabase.restoreDatabase(nonExistentPath),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('AppDatabaseService delegates backup, restore, and integrity checks', () async {
      final rawDb = await createTestDatabase(dbPath);
      await appDatabase.init(customDatabase: rawDb);

      final dbService = AppDatabaseService();
      Get.put<AppDatabaseService>(dbService, permanent: true);

      final integrity = await dbService.verifyIntegrity();
      expect(integrity, isTrue);

      final backupPath = p.join(tempDir.path, 'service_backup.db');
      final pathResult = await dbService.backupDatabase(targetPath: backupPath);
      expect(pathResult, equals(backupPath));
      expect(File(backupPath).existsSync(), isTrue);

      final restored = await dbService.restoreDatabase(backupPath);
      expect(restored, isTrue);
    });
  });
}
