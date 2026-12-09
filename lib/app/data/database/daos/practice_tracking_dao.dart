import 'package:sqflite/sqflite.dart';
import '../../enums/practice_enums.dart';
import '../../models/session_tracking_models.dart';
import '../database_constants.dart';

/// DAO for normalized live session, question, answer, skill, message,
/// review (11 decimal scores), review_feedback, and student/faculty tracking queries.
class PracticeTrackingDao {
  final Database db;

  PracticeTrackingDao(this.db);

  Future<void> upsertSession(SessionRecord session) async {
    await db.insert(
      DatabaseConstants.tableSessions,
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> completeSession(
    String sessionId, {
    required DateTime endedAt,
    required int durationSeconds,
    String status = 'completed',
  }) async {
    await db.update(
      DatabaseConstants.tableSessions,
      {
        'status': status,
        'ended_at': endedAt.millisecondsSinceEpoch,
        'duration_seconds': durationSeconds,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> insertSkills(
    String sessionId,
    List<SessionSkillRecord> skills,
  ) async {
    if (skills.isEmpty) return;
    final batch = db.batch();
    batch.delete(
      DatabaseConstants.tableSessionSkills,
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
    for (final skill in skills) {
      batch.insert(DatabaseConstants.tableSessionSkills, skill.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> insertQuestion(SessionQuestionRecord question) async {
    await db.insert(
      DatabaseConstants.tableSessionQuestions,
      question.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertAnswer(SessionAnswerRecord answer) async {
    await db.insert(
      DatabaseConstants.tableSessionAnswers,
      answer.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertMessage(SessionMessageRecord message) async {
    await db.insert(
      DatabaseConstants.tableSessionMessages,
      message.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> saveReviewAndFeedback({
    required SessionReviewRecord review,
    required List<ReviewFeedbackEntry> feedbackItems,
  }) async {
    await db.transaction((txn) async {
      await txn.delete(
        DatabaseConstants.tableReviewFeedback,
        where: 'session_id = ?',
        whereArgs: [review.sessionId],
      );
      await txn.delete(
        DatabaseConstants.tableSessionReviews,
        where: 'session_id = ?',
        whereArgs: [review.sessionId],
      );
      await txn.insert(
        DatabaseConstants.tableSessionReviews,
        review.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final item in feedbackItems) {
        await txn.insert(
          DatabaseConstants.tableReviewFeedback,
          ReviewFeedbackEntry(
            reviewId: review.id,
            sessionId: review.sessionId,
            feedbackType: item.feedbackType,
            title: item.title,
            description: item.description,
          ).toMap(),
        );
      }
    });
  }

  Future<List<SessionQuestionRecord>> getQuestionsBySessionId(
      String sessionId) async {
    final rows = await db.query(
      DatabaseConstants.tableSessionQuestions,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'question_index ASC',
    );
    return rows.map(SessionQuestionRecord.fromMap).toList();
  }

  Future<List<SessionAnswerRecord>> getAnswersBySessionId(
      String sessionId) async {
    final rows = await db.query(
      DatabaseConstants.tableSessionAnswers,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'answered_at ASC',
    );
    return rows.map(SessionAnswerRecord.fromMap).toList();
  }

  Future<List<SessionSkillRecord>> getSkillsBySessionId(
      String sessionId) async {
    final rows = await db.query(
      DatabaseConstants.tableSessionSkills,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'id ASC',
    );
    return rows.map(SessionSkillRecord.fromMap).toList();
  }

  Future<List<SessionMessageRecord>> getMessagesBySessionId(
      String sessionId) async {
    final rows = await db.query(
      DatabaseConstants.tableSessionMessages,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'created_at ASC',
    );
    return rows.map(SessionMessageRecord.fromMap).toList();
  }

  Future<SessionReviewRecord?> getReviewBySessionId(String sessionId) async {
    final rows = await db.query(
      DatabaseConstants.tableSessionReviews,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return SessionReviewRecord.fromMap(rows.first);
  }

  Future<List<ReviewFeedbackEntry>> getFeedbackBySessionId(
      String sessionId) async {
    final rows = await db.query(
      DatabaseConstants.tableReviewFeedback,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'id ASC',
    );
    return rows.map(ReviewFeedbackEntry.fromMap).toList();
  }

  /// Queries completed interview and conversation sessions by student
  /// enrollment number or user ID, including status, duration_seconds,
  /// all 11 decimal scores, and categorized feedback items.
  Future<List<StudentTrackedSessionSummary>> getCompletedSessionsByStudent({
    String? enrollmentNo,
    int? userId,
    PracticeModule? module,
  }) async {
    final whereClauses = <String>["status = 'completed'"];
    final whereArgs = <dynamic>[];

    if (enrollmentNo != null && enrollmentNo.trim().isNotEmpty) {
      whereClauses.add('enrollment_no = ?');
      whereArgs.add(enrollmentNo.trim());
    }
    if (userId != null) {
      whereClauses.add('user_id = ?');
      whereArgs.add(userId);
    }
    if (module != null) {
      whereClauses.add('module = ?');
      whereArgs.add(module.name);
    }

    final sessionRows = await db.query(
      DatabaseConstants.tableSessions,
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'started_at DESC',
    );

    final summaries = <StudentTrackedSessionSummary>[];
    for (final row in sessionRows) {
      final session = SessionRecord.fromMap(row);
      final review = await getReviewBySessionId(session.id);
      final feedback = await getFeedbackBySessionId(session.id);
      summaries.add(
        StudentTrackedSessionSummary(
          session: session,
          review: review,
          feedbackItems: feedback,
        ),
      );
    }
    return summaries;
  }
}
