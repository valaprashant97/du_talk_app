import 'dart:async';
import 'dart:io' show Directory, File, Platform;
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
  String? _currentDbPath;
  String? get currentDbPath => _currentDbPath;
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
      _currentDbPath = customDatabase.path;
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

    _currentDbPath = path;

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
        // Safely migrate user_profile schema (split full_name -> first_name/last_name,
        // add email if missing, remove phone_number) without losing existing data.
        await _migrateUserProfileIfNeeded(db);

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
        if (oldVersion < 2) {
          await _migrateUserProfileIfNeeded(db);
        }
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

  /// Safely migrates `user_profile` from legacy schema (`full_name`, `phone_number`)
  /// to v2 schema (`first_name`, `last_name`, no `phone_number`) inside a transaction.
  Future<void> _migrateUserProfileIfNeeded(Database database) async {
    try {
      final columns = await database.rawQuery(
        'PRAGMA table_info(${DatabaseConstants.tableUserProfile});',
      );
      if (columns.isEmpty) return;

      final colNames = columns.map((c) => c['name'].toString()).toSet();
      final hasFirstName =
          colNames.contains(DatabaseConstants.colProfileFirstName);
      final hasLastName =
          colNames.contains(DatabaseConstants.colProfileLastName);
      final hasLegacyFullName = colNames.contains('full_name');
      final hasLegacyPhone = colNames.contains('phone_number');
      final hasEmail = colNames.contains(DatabaseConstants.colProfileEmail);

      if (hasFirstName &&
          hasLastName &&
          hasEmail &&
          !hasLegacyFullName &&
          !hasLegacyPhone) {
        return;
      }

      await database.transaction((txn) async {
        const tempTable = 'user_profile_v2_tmp';
        await txn.execute('DROP TABLE IF EXISTS $tempTable;');
        await txn.execute('''
          CREATE TABLE $tempTable (
            ${DatabaseConstants.colProfileId} INTEGER PRIMARY KEY,
            ${DatabaseConstants.colProfileFirstName} TEXT NOT NULL,
            ${DatabaseConstants.colProfileLastName} TEXT NOT NULL DEFAULT '',
            ${DatabaseConstants.colProfileProgramme} TEXT NOT NULL,
            ${DatabaseConstants.colProfileEnrollmentNo} TEXT NOT NULL,
            ${DatabaseConstants.colProfileSemester} TEXT NOT NULL,
            ${DatabaseConstants.colProfileBatch} TEXT NOT NULL,
            ${DatabaseConstants.colProfileRollNo} TEXT NOT NULL,
            ${DatabaseConstants.colProfileEmail} TEXT,
            ${DatabaseConstants.colProfileUpdatedAt} INTEGER NOT NULL
          );
        ''');

        final existingRows =
            await txn.query(DatabaseConstants.tableUserProfile);
        for (final row in existingRows) {
          final String firstName;
          final String lastName;
          if (hasFirstName && hasLastName) {
            firstName =
                (row[DatabaseConstants.colProfileFirstName] ?? '').toString().trim();
            lastName =
                (row[DatabaseConstants.colProfileLastName] ?? '').toString().trim();
          } else {
            final legacyName = (row['full_name'] ?? '').toString();
            final split = ProfileModel.splitFullName(legacyName);
            firstName = split.firstName;
            lastName = split.lastName;
          }

          await txn.insert(tempTable, {
            DatabaseConstants.colProfileId: row[DatabaseConstants.colProfileId],
            DatabaseConstants.colProfileFirstName: firstName,
            DatabaseConstants.colProfileLastName: lastName,
            DatabaseConstants.colProfileProgramme:
                (row[DatabaseConstants.colProfileProgramme] ?? 'Not Specified')
                    .toString(),
            DatabaseConstants.colProfileEnrollmentNo:
                (row[DatabaseConstants.colProfileEnrollmentNo] ?? 'Not Set')
                    .toString(),
            DatabaseConstants.colProfileSemester:
                (row[DatabaseConstants.colProfileSemester] ?? '-').toString(),
            DatabaseConstants.colProfileBatch:
                (row[DatabaseConstants.colProfileBatch] ?? '-').toString(),
            DatabaseConstants.colProfileRollNo:
                (row[DatabaseConstants.colProfileRollNo] ?? '-').toString(),
            DatabaseConstants.colProfileEmail: hasEmail
                ? (row[DatabaseConstants.colProfileEmail] ?? '').toString()
                : '',
            DatabaseConstants.colProfileUpdatedAt:
                row[DatabaseConstants.colProfileUpdatedAt] ??
                    DateTime.now().millisecondsSinceEpoch,
          });
        }

        await txn.execute('DROP TABLE ${DatabaseConstants.tableUserProfile};');
        await txn.execute(
          'ALTER TABLE $tempTable RENAME TO ${DatabaseConstants.tableUserProfile};',
        );
      });
    } catch (e) {
      debugPrint('[AppDatabase] Note migrating user_profile table: $e');
    }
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
          firstName: 'Student',
          lastName: 'User',
          programme: 'Not Specified',
          enrollmentNo: 'Not Set',
          semester: '-',
          batch: '-',
          rollNo: '-',
          email: '',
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
        final seedMessages = getSeedMessagesForSession('chat_1');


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

  /// Returns authentic conversational transcripts for completed sessions.
  static List<TranscriptMessage> getSeedMessagesForSession(String sessionId) {
    switch (sessionId) {
      case 'chat_1':
        return const [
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

      case 'chat_2':
        return const [
          TranscriptMessage(
            id: 'chat2_msg_1',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'Hello! Welcome to your daily English conversation practice. How was your day today, and what did you spend most of your time doing?',
            timestamp: '02:15 PM',
          ),
          TranscriptMessage(
            id: 'chat2_msg_2',
            isAi: false,
            senderName: 'You',
            text:
                'Hi! My day was quite busy but productive. I woke up early at 6:30 AM, prepared breakfast, and attended my software engineering lectures at university. In the afternoon, I spent about three hours working on a group coding project with my classmates, and we managed to resolve a few challenging bugs.',
            timestamp: '02:16 PM',
          ),
          TranscriptMessage(
            id: 'chat2_msg_3',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'That sounds like a full and rewarding day! When you are working in a group, how do you usually communicate ideas to ensure everyone is on the same page?',
            timestamp: '02:17 PM',
          ),
          TranscriptMessage(
            id: 'chat2_msg_4',
            isAi: false,
            senderName: 'You',
            text:
                'We usually start with a quick fifteen-minute sync where everyone shares their progress and blockers. Furthermore, I try to listen carefully to my teammates\' perspectives before proposing solutions. If we have differing opinions, we write down the pros and cons and decide collaboratively.',
            timestamp: '02:18 PM',
          ),
          TranscriptMessage(
            id: 'chat2_msg_5',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'That is a very structured communication approach. What do you like to do in the evenings to unwind after such an intense day?',
            timestamp: '02:19 PM',
          ),
          TranscriptMessage(
            id: 'chat2_msg_6',
            isAi: false,
            senderName: 'You',
            text:
                'In the evenings, I usually take a walk in the local park while listening to my favorite English audiobooks or music. It really helps me clear my mind, relax, and maintain a healthy balance between study and personal life.',
            timestamp: '02:20 PM',
          ),
        ];

      case 'chat_3':
        return const [
          TranscriptMessage(
            id: 'chat3_msg_1',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'Welcome to your HR behavioral interview. Tell me about a time when you had to adapt quickly to an unexpected change in project requirements.',
            timestamp: '11:00 AM',
          ),
          TranscriptMessage(
            id: 'chat3_msg_2',
            isAi: false,
            senderName: 'You',
            text:
                'In our third-year web development project, our mentor asked us to switch our authentication system from traditional session cookies to JWT and OAuth just one week before submission. Firstly, I analyzed the architecture to identify affected endpoints. Secondly, I divided the work into auth middleware, token refresh logic, and UI state updates. As a result of this focused coordination, we completed the migration in four days with zero security regressions.',
            timestamp: '11:02 AM',
          ),
          TranscriptMessage(
            id: 'chat3_msg_3',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'Impressive adaptability. How do you handle constructive criticism when a senior team member reviews your work and points out flaws?',
            timestamp: '11:03 AM',
          ),
          TranscriptMessage(
            id: 'chat3_msg_4',
            isAi: false,
            senderName: 'You',
            text:
                'I view constructive criticism as one of the best ways to grow as an engineer. When a senior reviewer leaves feedback, I take time to understand the architectural reason behind their suggestions rather than reacting defensively. For example, during a recent code review, a mentor pointed out that my error handling could be improved with sealed classes. I researched the pattern, refactored the module, and thanked the reviewer for the insight.',
            timestamp: '11:05 AM',
          ),
        ];

      case 'chat_4':
        return const [
          TranscriptMessage(
            id: 'chat4_msg_1',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'Hello! Today we are exploring idioms and natural expressions in everyday English. Have you ever encountered a situation that seemed bad at first, but turned out to be a blessing in disguise?',
            timestamp: '04:10 PM',
          ),
          TranscriptMessage(
            id: 'chat4_msg_2',
            isAi: false,
            senderName: 'You',
            text:
                'Yes, absolutely! Last semester, I was not selected for a competitive college committee I had prepared weeks for. At first, I was quite dejected. However, having that free time allowed me to focus completely on competitive programming and build an open-source mobile app. That project later helped me land an internship interview, so it was truly a blessing in disguise.',
            timestamp: '04:12 PM',
          ),
          TranscriptMessage(
            id: 'chat4_msg_3',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'What a fantastic story! Have you ever had to bite the bullet and tackle something you were dreading?',
            timestamp: '04:13 PM',
          ),
          TranscriptMessage(
            id: 'chat4_msg_4',
            isAi: false,
            senderName: 'You',
            text:
                'Yes, definitely. I used to have severe stage fright and avoided speaking in front of large crowds. Last month, our club needed someone to present our annual project showcase to over a hundred people. I decided to bite the bullet and volunteer. I practiced diligently every evening, and the presentation went smoothly. It taught me that facing your fears head-on builds lasting confidence.',
            timestamp: '04:15 PM',
          ),
        ];

      case 'chat_5':
        return const [
          TranscriptMessage(
            id: 'chat5_msg_1',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'Welcome to your Full-Stack System Design mock interview. Today we are designing a scalable distributed notification service that delivers push notifications, SMS, and emails to millions of users. How would you design the system architecture?',
            timestamp: '03:00 PM',
          ),
          TranscriptMessage(
            id: 'chat5_msg_2',
            isAi: false,
            senderName: 'You',
            text:
                'To design a resilient notification system, I would use an event-driven architecture decoupled by message queues. Firstly, incoming notification requests are validated at an API Gateway and pushed to an Apache Kafka or RabbitMQ topic partitioned by user ID. Secondly, worker services consume messages from the queue, apply rate limiting to prevent spamming users, and dispatch requests to third-party providers such as FCM for push notifications or Twilio for SMS. Furthermore, we maintain a PostgreSQL database for audit logs and Redis for idempotency keys to ensure notifications are never delivered twice.',
            timestamp: '03:04 PM',
          ),
          TranscriptMessage(
            id: 'chat5_msg_3',
            isAi: true,
            senderName: 'DuTalk AI',
            text:
                'Excellent decoupling. How do you handle third-party provider failures or network outages while maintaining guaranteed delivery?',
            timestamp: '03:06 PM',
          ),
          TranscriptMessage(
            id: 'chat5_msg_4',
            isAi: false,
            senderName: 'You',
            text:
                'We handle downstream provider outages using a Dead Letter Queue with exponential backoff and jitter. If an external service returns a 5xx error or times out, the notification is routed to a retry queue with exponential delays. If repeated retries fail, it lands in the DLQ for operator inspection. Additionally, we implement circuit breakers to fast-fail traffic and switch to backup third-party providers automatically when error rates exceed our defined SLA threshold.',
            timestamp: '03:09 PM',
          ),
        ];

      default:
        return const [];
    }
  }

  /// Closes database connection.
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }

  /// Performs an SQLite database integrity check.
  /// Returns `true` if SQLite PRAGMA integrity_check returns 'ok'.
  Future<bool> verifyIntegrity() async {
    if (_db == null || !_db!.isOpen) {
      return false;
    }
    try {
      final result = await _db!.rawQuery('PRAGMA integrity_check;');
      if (result.isNotEmpty) {
        final val = result.first.values.first?.toString().toLowerCase();
        return val == 'ok';
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Backs up the active database file to [targetPath] or a timestamped file.
  /// Uses atomic SQLite `VACUUM INTO` if supported, falling back to safe file copy.
  Future<String?> backupDatabase({String? targetPath}) async {
    if (_db == null || !_db!.isOpen) {
      throw StateError('Cannot backup an uninitialized database.');
    }
    if (_currentDbPath == null || _currentDbPath == inMemoryDatabasePath) {
      return null;
    }

    final backupFile = targetPath ??
        p.join(
          p.dirname(_currentDbPath!),
          'backup_${p.basenameWithoutExtension(_currentDbPath!)}_${DateTime.now().millisecondsSinceEpoch}.db',
        );

    final destDir = Directory(p.dirname(backupFile));
    if (!destDir.existsSync()) {
      await destDir.create(recursive: true);
    }

    // Try atomic SQLite VACUUM INTO
    try {
      final escaped = backupFile.replaceAll("'", "''");
      await _db!.execute("VACUUM INTO '$escaped';");
      return backupFile;
    } catch (_) {
      // Fallback: flush WAL checkpoint and copy file
      try {
        await _db!.execute('PRAGMA wal_checkpoint(TRUNCATE);');
      } catch (_) {}
      final src = File(_currentDbPath!);
      if (await src.exists()) {
        await src.copy(backupFile);
        return backupFile;
      }
    }
    return null;
  }

  /// Restores the database from a given [backupFilePath].
  /// Validates integrity before restoring and re-initializes DAOs upon completion.
  Future<bool> restoreDatabase(String backupFilePath) async {
    final backupFile = File(backupFilePath);
    if (!await backupFile.exists()) {
      throw ArgumentError('Backup file does not exist: $backupFilePath');
    }

    if (_currentDbPath == null || _currentDbPath == inMemoryDatabasePath) {
      throw StateError('Cannot restore into an in-memory database path.');
    }

    // Verify backup file integrity
    initializeFfiIfNeeded();
    Database? tempDb;
    try {
      tempDb = await openDatabase(backupFilePath, readOnly: true);
      final integrity = await tempDb.rawQuery('PRAGMA integrity_check;');
      final status = integrity.isNotEmpty ? integrity.first.values.first?.toString().toLowerCase() : '';
      if (status != 'ok') {
        throw StateError('Backup file failed integrity check.');
      }
    } finally {
      await tempDb?.close();
    }

    final targetPath = _currentDbPath!;
    await close();

    // Copy backup over destination
    await backupFile.copy(targetPath);

    // Reopen database
    final reopenedDb = await openDatabase(
      targetPath,
      version: DatabaseConstants.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
      },
    );
    await init(customDatabase: reopenedDb);
    return true;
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
