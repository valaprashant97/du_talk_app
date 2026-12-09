import 'package:get/get.dart';
import 'package:sqflite/sqflite.dart';
import '../enums/practice_enums.dart';
import '../models/chat_session_item.dart';
import '../models/profile_model.dart';
import '../models/session_tracking_models.dart';
import '../models/transcript_message.dart';
import 'app_database.dart';
import 'daos/app_settings_dao.dart';
import 'daos/chat_session_dao.dart';
import 'daos/practice_tracking_dao.dart';
import 'daos/session_metrics_dao.dart';
import 'daos/transcript_message_dao.dart';
import 'daos/user_profile_dao.dart';

class AppDatabaseService extends GetxService {
  static AppDatabaseService get to => Get.find<AppDatabaseService>();

  final AppDatabase _database = AppDatabase.instance;

  AppDatabase get database => _database;
  Database get db => _database.db;

  UserProfileDao get profileDao => _database.userProfileDao;
  ChatSessionDao get chatSessionDao => _database.chatSessionDao;
  TranscriptMessageDao get transcriptDao => _database.transcriptMessageDao;
  SessionMetricsDao get metricsDao => _database.sessionMetricsDao;
  AppSettingsDao get settingsDao => _database.appSettingsDao;
  PracticeTrackingDao get practiceTrackingDao => _database.practiceTrackingDao;

  /// Initializes the underlying SQLite database.
  Future<AppDatabaseService> init({
    Database? customDatabase,
    bool inMemory = false,
    String dbName = 'dutalk_app.db',
  }) async {
    await _database.init(
      customDatabase: customDatabase,
      inMemory: inMemory,
      dbName: dbName,
    );
    return this;
  }

  // --- Profile Operations ---
  Future<ProfileModel> getProfile() async {
    final prof = await profileDao.getProfile();
    return prof ??
        const ProfileModel(
          fullName: 'Student User',
          programme: 'Not Specified',
          enrollmentNo: 'Not Set',
          semester: '-',
          batch: '-',
          rollNo: '-',
          email: '',
          phoneNumber: '',
        );
  }

  Future<int> updateProfile(ProfileModel profile) async {
    return await profileDao.insertOrUpdateProfile(profile);
  }

  // --- Session Operations ---
  Future<List<ChatSessionItem>> getAllSessions({
    PracticeModule? module,
    String? searchQuery,
  }) async {
    return await chatSessionDao.getAllSessions(
      module: module,
      searchQuery: searchQuery,
    );
  }

  Future<ChatSessionItem?> getSessionById(String id) async {
    return await chatSessionDao.getSessionById(id);
  }

  Future<int> saveSession(ChatSessionItem session) async {
    return await chatSessionDao.insertSession(session);
  }

  Future<int> renameSession(String id, String newTitle) async {
    return await chatSessionDao.renameSession(id, newTitle);
  }

  Future<int> deleteSession(String id) async {
    return await chatSessionDao.deleteSession(id);
  }

  Future<int> countSessions() async {
    return await chatSessionDao.countSessions();
  }

  Future<List<ChatSessionItem>> getSessionsForYear(int year) async {
    return await chatSessionDao.getSessionsForYear(year);
  }

  Future<int> purgeDummySessions() async {
    return await chatSessionDao.purgeDummySessions();
  }

  // --- Transcript Operations ---
  Future<List<TranscriptMessage>> getTranscriptMessages(String sessionId) async {
    return await transcriptDao.getMessagesBySessionId(sessionId);
  }

  Future<void> saveTranscriptMessages(
    String sessionId,
    List<TranscriptMessage> messages,
  ) async {
    await transcriptDao.insertMessages(sessionId, messages);
  }

  // --- Metrics Operations ---
  Future<List<SessionMetricItem>> getSessionMetrics(String sessionId) async {
    return await metricsDao.getMetricsBySessionId(sessionId);
  }

  Future<void> saveSessionMetrics(
    String sessionId,
    List<SessionMetricItem> metrics,
  ) async {
    await metricsDao.saveMetrics(sessionId, metrics);
  }

  // --- Composite Full Session Save ---
  /// Atomically saves a practice session, its live transcripts, and its evaluation metrics.
  Future<void> saveCompleteSession({
    required ChatSessionItem session,
    List<TranscriptMessage>? messages,
    List<SessionMetricItem>? metrics,
  }) async {
    await db.transaction((txn) async {
      await txn.insert(
        'chat_sessions',
        session.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (messages != null) {
        await txn.delete(
          'transcript_messages',
          where: 'session_id = ?',
          whereArgs: [session.id],
        );
        final now = DateTime.now().millisecondsSinceEpoch;
        int idx = 0;
        for (final msg in messages) {
          await txn.insert(
            'transcript_messages',
            msg.toMap(
              sessionId: session.id,
              createdAt: now + (idx++ * 10),
            ),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      if (metrics != null && metrics.isNotEmpty) {
        await txn.delete(
          'session_metrics',
          where: 'session_id = ?',
          whereArgs: [session.id],
        );
        for (final m in metrics) {
          await txn.insert(
            'session_metrics',
            m.toMap(),
          );
        }
      }
    });
  }

  // --- Backup, Restore & Integrity ---
  Future<bool> verifyIntegrity() => _database.verifyIntegrity();
  Future<String?> backupDatabase({String? targetPath}) => _database.backupDatabase(targetPath: targetPath);
  Future<bool> restoreDatabase(String backupFilePath) => _database.restoreDatabase(backupFilePath);

  // --- Settings Operations ---
  Future<String?> getSetting(String key, {String? defaultValue}) async {
    return await settingsDao.getSetting(key, defaultValue: defaultValue);
  }

  Future<void> setSetting(String key, String value) async {
    await settingsDao.setSetting(key, value);
  }

  // --- Normalized Live Session & Faculty Tracking Operations ---
  Future<void> upsertTrackedSession(SessionRecord session) =>
      practiceTrackingDao.upsertSession(session);

  Future<void> completeTrackedSession(
    String sessionId, {
    required DateTime endedAt,
    required int durationSeconds,
    String status = 'completed',
  }) =>
      practiceTrackingDao.completeSession(
        sessionId,
        endedAt: endedAt,
        durationSeconds: durationSeconds,
        status: status,
      );

  Future<void> saveSessionSkills(
    String sessionId,
    List<SessionSkillRecord> skills,
  ) =>
      practiceTrackingDao.insertSkills(sessionId, skills);

  Future<void> recordSessionQuestion(SessionQuestionRecord question) =>
      practiceTrackingDao.insertQuestion(question);

  Future<void> recordSessionAnswer(SessionAnswerRecord answer) =>
      practiceTrackingDao.insertAnswer(answer);

  Future<void> recordSessionMessage(SessionMessageRecord message) =>
      practiceTrackingDao.insertMessage(message);

  Future<void> saveSessionReviewAndFeedback({
    required SessionReviewRecord review,
    required List<ReviewFeedbackEntry> feedbackItems,
  }) =>
      practiceTrackingDao.saveReviewAndFeedback(
        review: review,
        feedbackItems: feedbackItems,
      );

  Future<List<StudentTrackedSessionSummary>> getCompletedSessionsByStudent({
    String? enrollmentNo,
    int? userId,
    PracticeModule? module,
  }) =>
      practiceTrackingDao.getCompletedSessionsByStudent(
        enrollmentNo: enrollmentNo,
        userId: userId,
        module: module,
      );

  @override
  void onClose() {
    _database.close();
    super.onClose();
  }
}
