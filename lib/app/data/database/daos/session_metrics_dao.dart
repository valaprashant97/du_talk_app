import 'package:sqflite/sqflite.dart';
import '../database_constants.dart';

class SessionMetricItem {
  final int? id;
  final String sessionId;
  final String title;
  final int score;
  final int? iconCodePoint;
  final String status;

  const SessionMetricItem({
    this.id,
    required this.sessionId,
    required this.title,
    required this.score,
    this.iconCodePoint,
    required this.status,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) DatabaseConstants.colMetricId: id,
      DatabaseConstants.colMetricSessionId: sessionId,
      DatabaseConstants.colMetricTitle: title,
      DatabaseConstants.colMetricScore: score,
      DatabaseConstants.colMetricIconCodePoint: iconCodePoint,
      DatabaseConstants.colMetricStatus: status,
    };
  }

  factory SessionMetricItem.fromMap(Map<String, dynamic> map) {
    return SessionMetricItem(
      id: map[DatabaseConstants.colMetricId] as int?,
      sessionId: map[DatabaseConstants.colMetricSessionId]?.toString() ?? '',
      title: map[DatabaseConstants.colMetricTitle]?.toString() ?? '',
      score: (map[DatabaseConstants.colMetricScore] as int?) ?? 0,
      iconCodePoint: map[DatabaseConstants.colMetricIconCodePoint] as int?,
      status: map[DatabaseConstants.colMetricStatus]?.toString() ?? '',
    );
  }
}

class SessionMetricsDao {
  final Database db;

  SessionMetricsDao(this.db);

  /// Retrieves all metrics for a given session.
  Future<List<SessionMetricItem>> getMetricsBySessionId(String sessionId) async {
    final results = await db.query(
      DatabaseConstants.tableSessionMetrics,
      where: '${DatabaseConstants.colMetricSessionId} = ?',
      whereArgs: [sessionId],
      orderBy: '${DatabaseConstants.colMetricId} ASC',
    );

    return results.map((map) => SessionMetricItem.fromMap(map)).toList();
  }

  /// Saves a list of session metrics in a batch transaction.
  Future<void> saveMetrics(
    String sessionId,
    List<SessionMetricItem> metrics,
  ) async {
    final batch = db.batch();
    // Delete any previous metrics for this session first
    batch.delete(
      DatabaseConstants.tableSessionMetrics,
      where: '${DatabaseConstants.colMetricSessionId} = ?',
      whereArgs: [sessionId],
    );

    for (final metric in metrics) {
      batch.insert(
        DatabaseConstants.tableSessionMetrics,
        metric.toMap(),
      );
    }
    await batch.commit(noResult: true);
  }

  /// Deletes all metrics for a session.
  Future<int> deleteMetricsBySessionId(String sessionId) async {
    return await db.delete(
      DatabaseConstants.tableSessionMetrics,
      where: '${DatabaseConstants.colMetricSessionId} = ?',
      whereArgs: [sessionId],
    );
  }
}
