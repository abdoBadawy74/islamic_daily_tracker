import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';

class AzkarLocalDatasource {
  final DatabaseHelper _dbHelper;

  AzkarLocalDatasource(this._dbHelper);

  String _dateStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<List<AzkarCategory>> getCategories() async {
    final db = await _dbHelper.database;
    final results = await db.query('azkar_categories');
    return results.map((e) => AzkarCategory.fromMap(e)).toList();
  }

  Future<List<AzkarItem>> getItemsByCategory(String categoryId) async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'azkar_items',
      where: 'category_id = ?',
      whereArgs: [categoryId],
    );
    return results.map((e) => AzkarItem.fromMap(e)).toList();
  }

  Future<List<AzkarItem>> getAllItems() async {
    final db = await _dbHelper.database;
    final results = await db.query('azkar_items');
    return results.map((e) => AzkarItem.fromMap(e)).toList();
  }

  Future<void> updateItemCount(String itemId, int newCount) async {
    final db = await _dbHelper.database;
    await db.update(
      'azkar_items',
      {'current_count': newCount},
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }

  /// Atomically increments an item's counter (capped at its repetitions) and
  /// returns the new count, or null if the item doesn't exist.
  Future<int?> incrementItemCount(String itemId) async {
    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      await txn.rawUpdate(
        'UPDATE azkar_items SET current_count = MIN(current_count + 1, repetitions) '
        'WHERE id = ?',
        [itemId],
      );
      final rows = await txn.rawQuery(
        'SELECT current_count FROM azkar_items WHERE id = ?',
        [itemId],
      );
      if (rows.isEmpty) return null;
      return rows.first['current_count'] as int?;
    });
  }

  Future<void> resetCategoryCounts(String categoryId) async {
    final db = await _dbHelper.database;
    await db.rawUpdate(
      'UPDATE azkar_items SET current_count = 0 WHERE category_id = ?',
      [categoryId],
    );
  }

  static const _lastResetKey = 'azkar_last_reset_date';

  /// Azkar counters are per-day: if the stored reset date isn't [today],
  /// zero every counter and remember today. Safe to call concurrently (runs in
  /// a transaction, so only the first caller of the day resets).
  /// Returns true if a reset happened.
  Future<bool> ensureDailyReset(DateTime today) async {
    final db = await _dbHelper.database;
    final todayStr = _dateStr(today);
    return db.transaction((txn) async {
      final rows = await txn.rawQuery(
        'SELECT value FROM app_settings WHERE key = ? LIMIT 1',
        [_lastResetKey],
      );
      final last = rows.isEmpty ? null : rows.first['value'] as String?;
      if (last == todayStr) return false;
      await txn.rawUpdate('UPDATE azkar_items SET current_count = 0');
      await txn.rawInsert(
        'INSERT OR REPLACE INTO app_settings(key, value) VALUES(?, ?)',
        [_lastResetKey, todayStr],
      );
      return true;
    });
  }

  static const _tasbihStateKey = 'tasbih_state';

  /// Raw JSON of the electronic tasbih state, or null if never saved.
  Future<String?> loadTasbihState() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT value FROM app_settings WHERE key = ? LIMIT 1',
      [_tasbihStateKey],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> saveTasbihState(String json) async {
    final db = await _dbHelper.database;
    await db.rawInsert(
      'INSERT OR REPLACE INTO app_settings(key, value) VALUES(?, ?)',
      [_tasbihStateKey, json],
    );
  }

  Future<List<AzkarProgress>> getProgressByDate(DateTime date) async {
    final db = await _dbHelper.database;
    final results = await db.query(
      'azkar_progress',
      where: 'date = ?',
      whereArgs: [_dateStr(date)],
    );
    return results.map((e) => AzkarProgress.fromMap(e)).toList();
  }

  Future<void> saveProgress(AzkarProgress progress) async {
    final db = await _dbHelper.database;
    final existing = await db.query(
      'azkar_progress',
      where: 'azkar_item_id = ? AND date = ?',
      whereArgs: [progress.azkarItemId, _dateStr(progress.date)],
    );
    if (existing.isNotEmpty) {
      await db.update(
        'azkar_progress',
        progress.toMap(),
        where: 'azkar_item_id = ? AND date = ?',
        whereArgs: [progress.azkarItemId, _dateStr(progress.date)],
      );
    } else {
      await db.insert('azkar_progress', progress.toMap());
    }
  }

  Future<void> resetDailyProgress(DateTime date) async {
    final db = await _dbHelper.database;
    await db.delete(
      'azkar_progress',
      where: 'date = ?',
      whereArgs: [_dateStr(date)],
    );
    await db.update('azkar_items', {'current_count': 0});
  }
}
