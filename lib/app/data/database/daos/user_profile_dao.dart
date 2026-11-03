import 'package:sqflite/sqflite.dart';
import '../../models/profile_model.dart';
import '../database_constants.dart';

class UserProfileDao {
  final Database db;

  UserProfileDao(this.db);

  /// Retrieves the current user profile (single row with id = 1).
  Future<ProfileModel?> getProfile({int id = 1}) async {
    final results = await db.query(
      DatabaseConstants.tableUserProfile,
      where: '${DatabaseConstants.colProfileId} = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (results.isNotEmpty) {
      return ProfileModel.fromMap(results.first);
    }
    return null;
  }

  /// Inserts or updates the user profile.
  Future<int> insertOrUpdateProfile(ProfileModel profile, {int id = 1}) async {
    final values = profile.toMap(id: id);
    return await db.insert(
      DatabaseConstants.tableUserProfile,
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes the user profile row.
  Future<int> deleteProfile({int id = 1}) async {
    return await db.delete(
      DatabaseConstants.tableUserProfile,
      where: '${DatabaseConstants.colProfileId} = ?',
      whereArgs: [id],
    );
  }
}
