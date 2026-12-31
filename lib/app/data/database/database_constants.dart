/// Constants for SQLite Database tables, columns, and DDL statements.
class DatabaseConstants {
  DatabaseConstants._();

  static const String databaseName = 'dutalk_app.db';
  static const int databaseVersion = 2;

  // --- Table: user_profile ---
  static const String tableUserProfile = 'user_profile';
  static const String colProfileId = 'id';
  static const String colProfileFirstName = 'first_name';
  static const String colProfileLastName = 'last_name';
  static const String colProfileProgramme = 'programme';
  static const String colProfileEnrollmentNo = 'enrollment_no';
  static const String colProfileSemester = 'semester';
  static const String colProfileBatch = 'batch';
  static const String colProfileRollNo = 'roll_no';
  static const String colProfileEmail = 'email';
  static const String colProfileUpdatedAt = 'updated_at';

  static const String createTableUserProfile = '''
    CREATE TABLE IF NOT EXISTS $tableUserProfile (
      $colProfileId INTEGER PRIMARY KEY,
      $colProfileFirstName TEXT NOT NULL,
      $colProfileLastName TEXT NOT NULL DEFAULT '',
      $colProfileProgramme TEXT NOT NULL,
      $colProfileEnrollmentNo TEXT NOT NULL,
      $colProfileSemester TEXT NOT NULL,
      $colProfileBatch TEXT NOT NULL,
      $colProfileRollNo TEXT NOT NULL,
      $colProfileEmail TEXT,
      $colProfileUpdatedAt INTEGER NOT NULL
    );
  ''';

  // --- Table: chat_sessions ---
  static const String tableChatSessions = 'chat_sessions';
  static const String colSessionId = 'id';
  static const String colSessionTitle = 'title';
  static const String colSessionModule = 'module';
  static const String colSessionUpdatedAt = 'updated_at';
  static const String colSessionStartTime = 'start_time';
  static const String colSessionEndTime = 'end_time';
  static const String colSessionScore = 'score';
  static const String colSessionMessageCount = 'message_count';
  static const String colSessionSummary = 'summary';
  static const String colSessionStrengths = 'strengths';
  static const String colSessionAreasToImprove = 'areas_to_improve';

  static const String createTableChatSessions = '''
    CREATE TABLE IF NOT EXISTS $tableChatSessions (
      $colSessionId TEXT PRIMARY KEY,
      $colSessionTitle TEXT NOT NULL,
      $colSessionModule TEXT NOT NULL,
      $colSessionUpdatedAt INTEGER NOT NULL,
      $colSessionStartTime INTEGER,
      $colSessionEndTime INTEGER,
      $colSessionScore INTEGER,
      $colSessionMessageCount INTEGER,
      $colSessionSummary TEXT,
      $colSessionStrengths TEXT,
      $colSessionAreasToImprove TEXT
    );
  ''';

  static const String indexChatSessionsUpdatedAt = '''
    CREATE INDEX IF NOT EXISTS idx_chat_sessions_updated_at 
    ON $tableChatSessions ($colSessionUpdatedAt DESC);
  ''';

  // --- Table: transcript_messages ---
  static const String tableTranscriptMessages = 'transcript_messages';
  static const String colMessageId = 'id';
  static const String colMessageSessionId = 'session_id';
  static const String colMessageIsAi = 'is_ai';
  static const String colMessageSenderName = 'sender_name';
  static const String colMessageText = 'text';
  static const String colMessageTimestamp = 'timestamp';
  static const String colMessageCreatedAt = 'created_at';

  static const String createTableTranscriptMessages = '''
    CREATE TABLE IF NOT EXISTS $tableTranscriptMessages (
      $colMessageId TEXT PRIMARY KEY,
      $colMessageSessionId TEXT NOT NULL,
      $colMessageIsAi INTEGER NOT NULL,
      $colMessageSenderName TEXT NOT NULL,
      $colMessageText TEXT NOT NULL,
      $colMessageTimestamp TEXT NOT NULL,
      $colMessageCreatedAt INTEGER NOT NULL,
      FOREIGN KEY ($colMessageSessionId) REFERENCES $tableChatSessions ($colSessionId) ON DELETE CASCADE
    );
  ''';

  static const String indexTranscriptMessagesSession = '''
    CREATE INDEX IF NOT EXISTS idx_transcript_messages_session_id 
    ON $tableTranscriptMessages ($colMessageSessionId, $colMessageCreatedAt ASC);
  ''';

  // --- Table: session_metrics ---
  static const String tableSessionMetrics = 'session_metrics';
  static const String colMetricId = 'id';
  static const String colMetricSessionId = 'session_id';
  static const String colMetricTitle = 'title';
  static const String colMetricScore = 'score';
  static const String colMetricIconCodePoint = 'icon_code_point';
  static const String colMetricStatus = 'status';

  static const String createTableSessionMetrics = '''
    CREATE TABLE IF NOT EXISTS $tableSessionMetrics (
      $colMetricId INTEGER PRIMARY KEY AUTOINCREMENT,
      $colMetricSessionId TEXT NOT NULL,
      $colMetricTitle TEXT NOT NULL,
      $colMetricScore INTEGER NOT NULL,
      $colMetricIconCodePoint INTEGER,
      $colMetricStatus TEXT NOT NULL,
      FOREIGN KEY ($colMetricSessionId) REFERENCES $tableChatSessions ($colSessionId) ON DELETE CASCADE
    );
  ''';

  static const String indexSessionMetricsSession = '''
    CREATE INDEX IF NOT EXISTS idx_session_metrics_session_id 
    ON $tableSessionMetrics ($colMetricSessionId);
  ''';

  // --- Table: app_settings ---
  static const String tableAppSettings = 'app_settings';
  static const String colSettingKey = 'key';
  static const String colSettingValue = 'value';

  static const String createTableAppSettings = '''
    CREATE TABLE IF NOT EXISTS $tableAppSettings (
      $colSettingKey TEXT PRIMARY KEY,
      $colSettingValue TEXT NOT NULL
    );
  ''';
}
