/// Constants for SQLite Database tables, columns, and DDL statements.
class DatabaseConstants {
  DatabaseConstants._();

  static const String databaseName = 'dutalk_app.db';
  static const int databaseVersion = 2;

  // --- Table: user_profile ---
  static const String tableUserProfile = 'user_profile';
  static const String colProfileId = 'id';
  static const String colProfileFullName = 'full_name';
  static const String colProfileProgramme = 'programme';
  static const String colProfileEnrollmentNo = 'enrollment_no';
  static const String colProfileSemester = 'semester';
  static const String colProfileBatch = 'batch';
  static const String colProfileRollNo = 'roll_no';
  static const String colProfileEmail = 'email';
  static const String colProfilePhoneNumber = 'phone_number';
  static const String colProfileUpdatedAt = 'updated_at';

  static const String createTableUserProfile = '''
    CREATE TABLE IF NOT EXISTS $tableUserProfile (
      $colProfileId INTEGER PRIMARY KEY,
      $colProfileFullName TEXT NOT NULL,
      $colProfileProgramme TEXT NOT NULL,
      $colProfileEnrollmentNo TEXT NOT NULL,
      $colProfileSemester TEXT NOT NULL,
      $colProfileBatch TEXT NOT NULL,
      $colProfileRollNo TEXT NOT NULL,
      $colProfileEmail TEXT,
      $colProfilePhoneNumber TEXT,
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

  // --- Normalized Practice Tracking Tables ---
  static const String tableSessions = 'sessions';
  static const String tableSessionQuestions = 'session_questions';
  static const String tableSessionAnswers = 'session_answers';
  static const String tableSessionSkills = 'session_skills';
  static const String tableSessionMessages = 'session_messages';
  static const String tableSessionReviews = 'session_reviews';
  static const String tableReviewFeedback = 'review_feedback';

  static const String createTableSessions = '''
    CREATE TABLE IF NOT EXISTS $tableSessions (
      id TEXT PRIMARY KEY,
      user_id INTEGER NOT NULL DEFAULT 1,
      enrollment_no TEXT NOT NULL DEFAULT '',
      module TEXT NOT NULL,
      title TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'active',
      duration_seconds INTEGER NOT NULL DEFAULT 0,
      started_at INTEGER NOT NULL,
      ended_at INTEGER,
      type_or_topic TEXT,
      role_or_personality TEXT,
      company_or_style TEXT,
      difficulty TEXT,
      language TEXT,
      education_or_goal TEXT
    );
  ''';

  static const String indexSessionsStudent = '''
    CREATE INDEX IF NOT EXISTS idx_sessions_student
    ON $tableSessions (enrollment_no, user_id, status, started_at DESC);
  ''';

  static const String createTableSessionQuestions = '''
    CREATE TABLE IF NOT EXISTS $tableSessionQuestions (
      id TEXT PRIMARY KEY,
      session_id TEXT NOT NULL,
      question_index INTEGER NOT NULL,
      question_text TEXT NOT NULL,
      asked_at INTEGER NOT NULL,
      FOREIGN KEY (session_id) REFERENCES $tableSessions (id) ON DELETE CASCADE
    );
  ''';

  static const String createTableSessionAnswers = '''
    CREATE TABLE IF NOT EXISTS $tableSessionAnswers (
      id TEXT PRIMARY KEY,
      session_id TEXT NOT NULL,
      question_id TEXT,
      answer_text TEXT NOT NULL,
      response_time_seconds REAL NOT NULL DEFAULT 0.0,
      answered_at INTEGER NOT NULL,
      FOREIGN KEY (session_id) REFERENCES $tableSessions (id) ON DELETE CASCADE
    );
  ''';

  static const String createTableSessionSkills = '''
    CREATE TABLE IF NOT EXISTS $tableSessionSkills (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id TEXT NOT NULL,
      skill_name TEXT NOT NULL,
      skill_category TEXT NOT NULL,
      FOREIGN KEY (session_id) REFERENCES $tableSessions (id) ON DELETE CASCADE
    );
  ''';

  static const String createTableSessionMessages = '''
    CREATE TABLE IF NOT EXISTS $tableSessionMessages (
      id TEXT PRIMARY KEY,
      session_id TEXT NOT NULL,
      role TEXT NOT NULL,
      content TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      FOREIGN KEY (session_id) REFERENCES $tableSessions (id) ON DELETE CASCADE
    );
  ''';

  static const String createTableSessionReviews = '''
    CREATE TABLE IF NOT EXISTS $tableSessionReviews (
      id TEXT PRIMARY KEY,
      session_id TEXT NOT NULL,
      module TEXT NOT NULL,
      summary TEXT NOT NULL,
      overall_score REAL NOT NULL DEFAULT 0.0,
      confidence_score REAL NOT NULL DEFAULT 0.0,
      communication_score REAL,
      answer_quality_score REAL,
      technical_knowledge_score REAL,
      problem_solving_score REAL,
      answer_structure_score REAL,
      english_fluency_score REAL NOT NULL DEFAULT 0.0,
      professionalism_score REAL,
      interview_readiness_score REAL,
      response_relevance_score REAL,
      grammar_score REAL,
      vocabulary_score REAL,
      pronunciation_score REAL,
      sentence_formation_score REAL,
      speaking_clarity_score REAL,
      comprehension_score REAL,
      conversation_skill_score REAL,
      filler_word_score REAL,
      created_at INTEGER NOT NULL,
      FOREIGN KEY (session_id) REFERENCES $tableSessions (id) ON DELETE CASCADE
    );
  ''';

  static const String createTableReviewFeedback = '''
    CREATE TABLE IF NOT EXISTS $tableReviewFeedback (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      review_id TEXT NOT NULL,
      session_id TEXT NOT NULL,
      feedback_type TEXT NOT NULL,
      title TEXT NOT NULL,
      description TEXT NOT NULL,
      FOREIGN KEY (review_id) REFERENCES $tableSessionReviews (id) ON DELETE CASCADE,
      FOREIGN KEY (session_id) REFERENCES $tableSessions (id) ON DELETE CASCADE
    );
  ''';
}
