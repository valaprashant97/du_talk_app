import 'package:sqflite/sqflite.dart';
import '../database_constants.dart';

class AppSettingsDao {
  final Database db;

  AppSettingsDao(this.db);

  /// Retrieves a string setting by key.
  Future<String?> getSetting(String key, {String? defaultValue}) async {
    final results = await db.query(
      DatabaseConstants.tableAppSettings,
      where: '${DatabaseConstants.colSettingKey} = ?',
      whereArgs: [key],
      limit: 1,
    );

    if (results.isNotEmpty) {
      return results.first[DatabaseConstants.colSettingValue]?.toString() ?? defaultValue;
    }
    return defaultValue;
  }

  /// Sets or updates a string setting.
  Future<void> setSetting(String key, String value) async {
    await db.insert(
      DatabaseConstants.tableAppSettings,
      {
        DatabaseConstants.colSettingKey: key,
        DatabaseConstants.colSettingValue: value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves all settings as a key-value map.
  Future<Map<String, String>> getAllSettings() async {
    final results = await db.query(DatabaseConstants.tableAppSettings);
    final map = <String, String>{};
    for (final row in results) {
      final key = row[DatabaseConstants.colSettingKey]?.toString();
      final val = row[DatabaseConstants.colSettingValue]?.toString();
      if (key != null && val != null) {
        map[key] = val;
      }
    }
    return map;
  }

  /// Deletes a setting by key.
  Future<int> deleteSetting(String key) async {
    return await db.delete(
      DatabaseConstants.tableAppSettings,
      where: '${DatabaseConstants.colSettingKey} = ?',
      whereArgs: [key],
    );
  }

  // --- Convenience Typed Helpers ---

  Future<bool?> getBool(String key, {bool? defaultValue}) async {
    final val = await getSetting(key);
    if (val == null) return defaultValue;
    return val == 'true' || val == '1';
  }

  Future<void> setBool(String key, bool value) async {
    await setSetting(key, value.toString());
  }

  Future<int?> getInt(String key, {int? defaultValue}) async {
    final val = await getSetting(key);
    if (val == null) return defaultValue;
    return int.tryParse(val) ?? defaultValue;
  }

  Future<void> setInt(String key, int value) async {
    await setSetting(key, value.toString());
  }

  Future<double?> getDouble(String key, {double? defaultValue}) async {
    final val = await getSetting(key);
    if (val == null) return defaultValue;
    return double.tryParse(val) ?? defaultValue;
  }

  Future<void> setDouble(String key, double value) async {
    await setSetting(key, value.toString());
  }
}
