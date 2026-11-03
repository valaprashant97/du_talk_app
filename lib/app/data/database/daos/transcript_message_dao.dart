import 'package:sqflite/sqflite.dart';
import '../../models/transcript_message.dart';
import '../database_constants.dart';

class TranscriptMessageDao {
  final Database db;

  TranscriptMessageDao(this.db);

  /// Retrieves all transcript messages for a given session, ordered by `created_at ASC`.
  Future<List<TranscriptMessage>> getMessagesBySessionId(String sessionId) async {
    final results = await db.query(
      DatabaseConstants.tableTranscriptMessages,
      where: '${DatabaseConstants.colMessageSessionId} = ?',
      whereArgs: [sessionId],
      orderBy: '${DatabaseConstants.colMessageCreatedAt} ASC',
    );

    return results.map((map) => TranscriptMessage.fromMap(map)).toList();
  }

  /// Inserts a single transcript message belonging to a session.
  Future<int> insertMessage(
    String sessionId,
    TranscriptMessage message, {
    int? createdAt,
  }) async {
    return await db.insert(
      DatabaseConstants.tableTranscriptMessages,
      message.toMap(sessionId: sessionId, createdAt: createdAt),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Inserts a list of transcript messages in a batch transaction.
  Future<void> insertMessages(
    String sessionId,
    List<TranscriptMessage> messages,
  ) async {
    if (messages.isEmpty) return;
    final batch = db.batch();
    final now = DateTime.now().millisecondsSinceEpoch;
    int index = 0;
    for (final message in messages) {
      batch.insert(
        DatabaseConstants.tableTranscriptMessages,
        message.toMap(
          sessionId: sessionId,
          createdAt: now + (index++ * 10), // preserve chronological ordering
        ),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Deletes all messages belonging to a session.
  Future<int> deleteMessagesBySessionId(String sessionId) async {
    return await db.delete(
      DatabaseConstants.tableTranscriptMessages,
      where: '${DatabaseConstants.colMessageSessionId} = ?',
      whereArgs: [sessionId],
    );
  }

  /// Counts total messages in a session.
  Future<int> countMessagesBySessionId(String sessionId) async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM ${DatabaseConstants.tableTranscriptMessages} WHERE ${DatabaseConstants.colMessageSessionId} = ?',
        [sessionId],
      ),
    );
    return count ?? 0;
  }
}
