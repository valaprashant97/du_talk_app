import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../enums/practice_enums.dart';
import '../models/chat_session_item.dart';
import '../models/profile_model.dart';
import '../models/transcript_message.dart';
import 'daos/app_settings_dao.dart';
import 'daos/chat_session_dao.dart';
import 'daos/session_metrics_dao.dart';
import 'daos/transcript_message_dao.dart';
import 'daos/user_profile_dao.dart';
import 'database_constants.dart';

class AppDatabase {
  static AppDatabase? _instance;
  static AppDatabase get instance => _instance ??= AppDatabase._();

  AppDatabase._();

  Database? _db;
  Database get db {
    if (_db == null || !_db!.isOpen) {
      throw StateError('Database has not been initialized. Call AppDatabase.instance.init() first.');
    }
    return _db!;
  }

  bool get isInitialized => _db != null && _db!.isOpen;

  // DAOs
  late UserProfileDao userProfileDao;
  late ChatSessionDao chatSessionDao;
  late TranscriptMessageDao transcriptMessageDao;
  late SessionMetricsDao sessionMetricsDao;
  late AppSettingsDao appSettingsDao;

  static bool _ffiInitialized = false;

  /// Ensures SQLite FFI is properly registered for Desktop (Windows, macOS, Linux)
  /// and unit/widget test environments.
  static void initializeFfiIfNeeded() {
    if (kIsWeb || _ffiInitialized) return;
    if (Platform.isWindows ||
        Platform.isLinux ||
        Platform.isMacOS ||
        Platform.environment.containsKey('FLUTTER_TEST')) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiInitialized = true;
    }
  }

  /// Initializes the SQLite database.
  ///
  /// - Pass [customDatabase] to inject an existing or mock database.
  /// - Set [inMemory] to true for isolated, fast in-memory execution (ideal for tests).
  /// - [dbName] overrides default filename if specified.
  Future<AppDatabase> init({
    Database? customDatabase,
    bool inMemory = false,
    String dbName = DatabaseConstants.databaseName,
  }) async {
    if (_db != null && _db!.isOpen) {
      return this;
    }

    initializeFfiIfNeeded();

    if (customDatabase != null) {
      _db = customDatabase;
      _initDaos(_db!);
      return this;
    }

    final isTest = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    String path;
    if (inMemory || isTest) {
      path = inMemoryDatabasePath;
    } else {
      path = await _resolveDatabasePath(dbName);
    }

    _db = await openDatabase(
      path,
      version: DatabaseConstants.databaseVersion,
      onConfigure: (db) async {
        // Enforce SQLite Foreign Key constraints
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: (db, version) async {
        await _createTables(db);
        await seedDefaultData(db, seedDemoSessions: inMemory || isTest);
      },
      onOpen: (db) async {
        // Ensure email & phone_number columns exist for existing databases
        try {
          final columns = await db.rawQuery(
              'PRAGMA table_info(${DatabaseConstants.tableUserProfile});');
          final colNames = columns.map((c) => c['name'].toString()).toSet();
          if (!colNames.contains(DatabaseConstants.colProfileEmail)) {
            await db.execute(
                'ALTER TABLE ${DatabaseConstants.tableUserProfile} ADD COLUMN ${DatabaseConstants.colProfileEmail} TEXT;');
          }
          if (!colNames.contains(DatabaseConstants.colProfilePhoneNumber)) {
            await db.execute(
                'ALTER TABLE ${DatabaseConstants.tableUserProfile} ADD COLUMN ${DatabaseConstants.colProfilePhoneNumber} TEXT;');
          }
        } catch (_) {}

        // Automatically purge dummy sessions from persistent local user database
        if (!inMemory && !isTest) {
          try {
            await db.delete(
              DatabaseConstants.tableChatSessions,
              where:
                  "${DatabaseConstants.colSessionId} IN ('chat_1', 'chat_2', 'chat_3', 'chat_4', 'chat_5')",
            );
          } catch (_) {}
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Migration hooks for future versions
      },
    );

    _initDaos(_db!);
    return this;
  }

  void _initDaos(Database database) {
    userProfileDao = UserProfileDao(database);
    chatSessionDao = ChatSessionDao(database);
    transcriptMessageDao = TranscriptMessageDao(database);
    sessionMetricsDao = SessionMetricsDao(database);
    appSettingsDao = AppSettingsDao(database);
  }

  Future<String> _resolveDatabasePath(String dbName) async {
    try {
      if (!kIsWeb &&
          (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
        final supportDir = await getApplicationSupportDirectory();
        await supportDir.create(recursive: true);
        return p.join(supportDir.path, dbName);
      }
      final dbFolder = await getDatabasesPath();
      return p.join(dbFolder, dbName);
    } catch (_) {
      try {
        final docDir = await getApplicationDocumentsDirectory();
        return p.join(docDir.path, dbName);
      } catch (_) {
        return dbName;
      }
    }
  }

  Future<void> _createTables(Database database) async {
    await database.execute(DatabaseConstants.createTableUserProfile);
    await database.execute(DatabaseConstants.createTableChatSessions);
    await database.execute(DatabaseConstants.indexChatSessionsUpdatedAt);
    await database.execute(DatabaseConstants.createTableTranscriptMessages);
    await database.execute(DatabaseConstants.indexTranscriptMessagesSession);
    await database.execute(DatabaseConstants.createTableSessionMetrics);
    await database.execute(DatabaseConstants.indexSessionMetricsSession);
    await database.execute(DatabaseConstants.createTableAppSettings);
  }

  /// Seeds default application data (Student Profile, Seed Sessions, Default Transcripts, App Settings).
  Future<void> seedDefaultData(
    Database database, {
    bool seedDemoSessions = true,
  }) async {
    await database.transaction((txn) async {
      // 1. Seed Student Profile
      await txn.insert(
        DatabaseConstants.tableUserProfile,
        const ProfileModel(
          fullName: 'Vala Prashant maheshbhai',
          programme: 'B. Tech (CSE)',
          enrollmentNo: '24010101294',
          semester: '5',
          batch: 'A13',
          rollNo: '315',
          email: '24010101294@darshan.ac.in',
          phoneNumber: '+91 98765 43210',
        ).toMap(id: 1),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      // 2. Seed Initial Practice Sessions (Used in isolated unit/integration tests)
      if (seedDemoSessions) {
        final now = DateTime.now();
        final seedSessions = [
          ChatSessionItem(
            id: 'chat_1',
            title: 'Flutter Developer Interview',
            module: PracticeModule.mockInterview,
            updatedAt: now.subtract(const Duration(minutes: 15)),
            startTime: now.subtract(const Duration(minutes: 32)),
            endTime: now.subtract(const Duration(minutes: 15)),
            score: 79,
            messageCount: 18,
            summary:
                'Demonstrated good technical knowledge in Flutter and state management with clear, relevant responses.',
            strengths: const [
              'Good technical knowledge',
              'Relevant answers',
              'Clear problem-solving approach',
            ],
            areasToImprove: const [
              'Improve answer structure with STAR method',
              'Give more concise responses on edge cases',
            ],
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
            summary:
                'Spoke with great confidence, natural conversational pacing, and strong comprehension on daily topics.',
            strengths: const [
              'Good speaking confidence',
              'Clear sentence formation',
              'Natural conversational rhythm',
            ],
            areasToImprove: const [
              'Reduce filler words',
              'Improve vocabulary variety',
            ],
          ),
          ChatSessionItem(
            id: 'chat_3',
            title: 'HR Behavioral Round',
            module: PracticeModule.mockInterview,
            updatedAt: now.subtract(const Duration(days: 1)),
            startTime: now.subtract(const Duration(days: 1, minutes: 45)),
            endTime: now.subtract(const Duration(days: 1)),
            score: 83,
            messageCount: 14,
            summary:
                'Polite and professional delivery with solid situational reasoning. Clear articulation of career goals.',
            strengths: const [
              'Professional composure and polite demeanor',
              'Strong alignment with team collaboration values',
            ],
            areasToImprove: const [
              'Highlight quantifiable achievements from past projects',
              'Structure responses with succinct conclusions',
            ],
          ),
          ChatSessionItem(
            id: 'chat_4',
            title: 'Casual Conversation & Idioms',
            module: PracticeModule.englishConversation,
            updatedAt: now.subtract(const Duration(days: 2)),
            startTime: now.subtract(const Duration(days: 2, minutes: 15)),
            endTime: now.subtract(const Duration(days: 2)),
            score: 88,
            messageCount: 16,
            summary:
                'Excellent spontaneous conversational flow with accurate idioms and active listening comprehension.',
            strengths: const [
              'Expressive conversational tone and rich vocabulary',
              'High listening comprehension and natural inflection',
            ],
            areasToImprove: const [
              'Watch subtle subject-verb agreement in fast speech',
            ],
          ),
          ChatSessionItem(
            id: 'chat_5',
            title: 'Full-Stack System Design Mock',
            module: PracticeModule.mockInterview,
            updatedAt: now.subtract(const Duration(days: 4)),
            startTime: now.subtract(const Duration(days: 4, minutes: 50)),
            endTime: now.subtract(const Duration(days: 4)),
            score: 77,
            messageCount: 22,
            summary:
                'Good high-level architectural insight with structured breakdown of system components and caching layers.',
            strengths: const [
              'Logical system decomposition and data modeling',
              'Confident articulation of trade-offs',
            ],
            areasToImprove: const [
              'Detail microservice failover and telemetry metrics',
              'Manage time allocation across high-level vs deep-dive',
            ],
          ),
        ];

        for (final session in seedSessions) {
          await txn.insert(
            DatabaseConstants.tableChatSessions,
            session.toMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }

        // 3. Seed Transcript Messages for chat_1 in test runs
        const seedMessages = [
          TranscriptMessage(
            id: 'chat1_msg_1',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'Hello! Welcome to your technical interview for the Senior Flutter Developer position. Let\'s start with your architectural experience. What design patterns do you usually prefer in complex Flutter apps?',
            timestamp: '10:21 AM',
          ),
          TranscriptMessage(
            id: 'chat1_msg_2',
            isAi: false,
            senderName: 'You',
            text:
                'Hi! Thanks for having me. I usually advocate for Clean Architecture combined with BLoC or GetX depending on project scale. We strictly separate the domain, data, and presentation layers to maintain testability and modularity.',
            timestamp: '10:22 AM',
          ),
          TranscriptMessage(
            id: 'chat1_msg_3',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'That makes complete sense. How do you approach asynchronous error handling and state propagation across those distinct layers?',
            timestamp: '10:23 AM',
          ),
          TranscriptMessage(
            id: 'chat1_msg_4',
            isAi: false,
            senderName: 'You',
            text:
                'In the domain layer, we return Either types or custom Result objects from functional programming. That way, failures are treated as first-class return types rather than uncaught exceptions.',
            timestamp: '10:23 AM',
          ),
          TranscriptMessage(
            id: 'chat1_msg_5',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'Could you explain the architectural difference between Flutter\'s StatelessWidget and StatefulWidget, and how the Element tree manages their lifecycle during state changes?',
            timestamp: '10:24 AM',
          ),
        ];

        int timeOffset = 1000;
        for (final msg in seedMessages) {
          await txn.insert(
            DatabaseConstants.tableTranscriptMessages,
            msg.toMap(
              sessionId: 'chat_1',
              createdAt:
                  now.millisecondsSinceEpoch - 100000 + (timeOffset += 1000),
            ),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }

      // 4. Seed Default Settings
      final defaultSettings = {
        'theme_mode': 'system',
        'tts_voice_gender': 'male',
        'tts_voice_volume': '0.8',
        'tts_speech_speed': '1.0',
        'tts_is_muted': 'false',
        'ai_active_provider': 'ollama',
      };

      for (final entry in defaultSettings.entries) {
        await txn.insert(
          DatabaseConstants.tableAppSettings,
          {
            DatabaseConstants.colSettingKey: entry.key,
            DatabaseConstants.colSettingValue: entry.value,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
  }

  /// Closes database connection.
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }

  /// Clears all tables for clean testing state.
  Future<void> clearAllData() async {
    if (_db != null && _db!.isOpen) {
      await _db!.delete(DatabaseConstants.tableTranscriptMessages);
      await _db!.delete(DatabaseConstants.tableSessionMetrics);
      await _db!.delete(DatabaseConstants.tableChatSessions);
      await _db!.delete(DatabaseConstants.tableUserProfile);
      await _db!.delete(DatabaseConstants.tableAppSettings);
    }
  }
}
