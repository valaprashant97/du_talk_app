import 'package:sqflite/sqflite.dart';
import '../../enums/practice_enums.dart';
import '../../models/chat_session_item.dart';
import '../database_constants.dart';

class ChatSessionDao {
  final Database db;

  ChatSessionDao(this.db);

  /// Retrieves all chat sessions, optionally filtered by module or search keyword,
  /// ordered by `updated_at DESC`.
  Future<List<ChatSessionItem>> getAllSessions({
    PracticeModule? module,
    String? searchQuery,
  }) async {
    String? whereClause;
    List<dynamic>? whereArgs;

    if (module != null && searchQuery != null && searchQuery.trim().isNotEmpty) {
      whereClause =
          '${DatabaseConstants.colSessionModule} = ? AND ${DatabaseConstants.colSessionTitle} LIKE ?';
      whereArgs = [module.name, '%${searchQuery.trim()}%'];
    } else if (module != null) {
      whereClause = '${DatabaseConstants.colSessionModule} = ?';
      whereArgs = [module.name];
    } else if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      whereClause = '${DatabaseConstants.colSessionTitle} LIKE ?';
      whereArgs = ['%${searchQuery.trim()}%'];
    }

    final results = await db.query(
      DatabaseConstants.tableChatSessions,
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: '${DatabaseConstants.colSessionUpdatedAt} DESC',
    );

    return results.map((map) => ChatSessionItem.fromMap(map)).toList();
  }

  /// Retrieves a specific chat session by ID.
  Future<ChatSessionItem?> getSessionById(String id) async {
    final results = await db.query(
      DatabaseConstants.tableChatSessions,
      where: '${DatabaseConstants.colSessionId} = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (results.isNotEmpty) {
      return ChatSessionItem.fromMap(results.first);
    }
    return null;
  }

  /// Inserts a new chat session into SQLite.
  Future<int> insertSession(ChatSessionItem session) async {
    return await db.insert(
      DatabaseConstants.tableChatSessions,
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Inserts multiple chat sessions in a batch transaction.
  Future<void> insertSessions(List<ChatSessionItem> sessions) async {
    final batch = db.batch();
    for (final session in sessions) {
      batch.insert(
        DatabaseConstants.tableChatSessions,
        session.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Updates an existing chat session.
  Future<int> updateSession(ChatSessionItem session) async {
    return await db.update(
      DatabaseConstants.tableChatSessions,
      session.toMap(),
      where: '${DatabaseConstants.colSessionId} = ?',
      whereArgs: [session.id],
    );
  }

  /// Renames a chat session and updates the updatedAt timestamp.
  Future<int> renameSession(
    String id,
    String newTitle, {
    DateTime? updatedAt,
  }) async {
    final updateTime = updatedAt ?? DateTime.now();
    return await db.update(
      DatabaseConstants.tableChatSessions,
      {
        DatabaseConstants.colSessionTitle: newTitle.trim(),
        DatabaseConstants.colSessionUpdatedAt: updateTime.millisecondsSinceEpoch,
      },
      where: '${DatabaseConstants.colSessionId} = ?',
      whereArgs: [id],
    );
  }

  /// Deletes a chat session by ID. Foreign key cascades automatically delete
  /// associated transcript messages and metrics.
  Future<int> deleteSession(String id) async {
    return await db.delete(
      DatabaseConstants.tableChatSessions,
      where: '${DatabaseConstants.colSessionId} = ?',
      whereArgs: [id],
    );
  }

  /// Deletes all chat sessions.
  Future<int> deleteAllSessions() async {
    return await db.delete(DatabaseConstants.tableChatSessions);
  }

  /// Returns total count of chat sessions.
  Future<int> countSessions() async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM ${DatabaseConstants.tableChatSessions}'),
    );
    return count ?? 0;
  }

  /// Retrieves all chat sessions completed in a given calendar year.
  Future<List<ChatSessionItem>> getSessionsForYear(int year) async {
    final startOfYear = DateTime(year, 1, 1).millisecondsSinceEpoch;
    final endOfYear =
        DateTime(year, 12, 31, 23, 59, 59, 999).millisecondsSinceEpoch;

    final results = await db.query(
      DatabaseConstants.tableChatSessions,
      where:
          '${DatabaseConstants.colSessionUpdatedAt} >= ? AND ${DatabaseConstants.colSessionUpdatedAt} <= ?',
      whereArgs: [startOfYear, endOfYear],
      orderBy: '${DatabaseConstants.colSessionUpdatedAt} ASC',
    );

    return results.map((map) => ChatSessionItem.fromMap(map)).toList();
  }

  /// Purges legacy seed / dummy sessions (chat_1 ... chat_5) from the database.
  Future<int> purgeDummySessions() async {
    return await db.delete(
      DatabaseConstants.tableChatSessions,
      where:
          "${DatabaseConstants.colSessionId} IN ('chat_1', 'chat_2', 'chat_3', 'chat_4', 'chat_5')",
    );
  }
}
