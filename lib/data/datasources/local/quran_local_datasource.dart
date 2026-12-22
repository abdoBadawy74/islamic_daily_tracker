import 'dart:convert';

import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/data/models/quran_progress.dart';
import 'package:uuid/uuid.dart';

class QuranLocalDatasource {
  final DatabaseHelper _dbHelper;
  final _uuid = const Uuid();

  QuranLocalDatasource(this._dbHelper);

  String _dateStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<QuranProgress?> getProgressByDate(DateTime date) async {
    final db = await _dbHelper.database;
    final results = await db.query('quran_progress', where: 'date = ?', whereArgs: [_dateStr(date)]);
    if (results.isEmpty) return null;
    return QuranProgress.fromMap(results.first);
  }

  Future<void> saveProgress(QuranProgress progress) async {
    final db = await _dbHelper.database;
    final existing = await db.query('quran_progress', where: 'date = ?', whereArgs: [_dateStr(progress.date)]);
    if (existing.isNotEmpty) {
      await db.update('quran_progress', progress.toMap(), where: 'date = ?', whereArgs: [_dateStr(progress.date)]);
    } else {
      final map = progress.copyWith(id: _uuid.v4()).toMap();
      await db.insert('quran_progress', map);
    }
  }

  Future<List<QuranProgress>> getProgressByDateRange(DateTime start, DateTime end) async {
    final db = await _dbHelper.database;
    final results = await db.query('quran_progress',
        where: 'date >= ? AND date <= ?', whereArgs: [_dateStr(start), _dateStr(end)], orderBy: 'date DESC');
    return results.map((e) => QuranProgress.fromMap(e)).toList();
  }

  Future<int> getTotalPagesRead() async {
    final db = await _dbHelper.database;
    final result = await db.rawQuery('SELECT SUM(pages_read) as total FROM quran_progress');
    return (result.first['total'] as int?) ?? 0;
  }

  // ---------------------------------------------------------------------------
  // Last reading position (independent of the per-day rows)
  // ---------------------------------------------------------------------------

  static const _lastPositionKey = 'quran_last_position';

  Future<QuranLastPosition?> getLastPosition() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT value FROM app_settings WHERE key = ? LIMIT 1',
      [_lastPositionKey],
    );
    if (rows.isNotEmpty) {
      try {
        final decoded = jsonDecode(rows.first['value'] as String);
        if (decoded is Map<String, dynamic>) {
          return QuranLastPosition.fromJson(decoded);
        }
      } catch (_) {
        // Corrupt value: fall through to the history lookup.
      }
    }
    // Fallback for data saved before the dedicated key existed: latest row
    // that recorded a position.
    final latest = await db.query(
      'quran_progress',
      where: 'surah_number IS NOT NULL AND last_surah_name IS NOT NULL',
      orderBy: 'date DESC',
      limit: 1,
    );
    if (latest.isEmpty) return null;
    final row = latest.first;
    return QuranLastPosition(
      surahNumber: row['surah_number'] as int,
      surahName: row['last_surah_name'] as String,
      ayahNumber: row['ayah_number'] as int?,
    );
  }

  Future<void> saveLastPosition(QuranLastPosition position) async {
    final db = await _dbHelper.database;
    await db.rawInsert(
      'INSERT OR REPLACE INTO app_settings(key, value) VALUES(?, ?)',
      [_lastPositionKey, jsonEncode(position.toJson())],
    );
  }

  // ---------------------------------------------------------------------------
  // Link with the home "ورد القرآن" worship so both views agree
  // ---------------------------------------------------------------------------

  static const quranWirdName = 'ورد القرآن';

  Future<QuranWirdWorship?> getQuranWirdWorship() async {
    final db = await _dbHelper.database;
    List<Map<String, Object?>> rows;
    try {
      rows = await db.rawQuery(
        "SELECT id, target FROM worships WHERE seed_key = 'quran_wird' OR name = ? "
        'ORDER BY is_active DESC LIMIT 1',
        [quranWirdName],
      );
    } catch (_) {
      // Older schema without seed_key.
      rows = await db.rawQuery(
        'SELECT id, target FROM worships WHERE name = ? ORDER BY is_active DESC LIMIT 1',
        [quranWirdName],
      );
    }
    if (rows.isEmpty) return null;
    final target = rows.first['target'] as int?;
    return QuranWirdWorship(
      id: rows.first['id'] as String,
      target: (target == null || target <= 0) ? 1 : target,
    );
  }

  /// Current value of the "ورد القرآن" daily record for [date] (0 if none).
  Future<int> getQuranWirdValue(String worshipId, DateTime date) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT current_value FROM daily_records WHERE worship_id = ? AND date = ? LIMIT 1',
      [worshipId, _dateStr(date)],
    );
    if (rows.isEmpty) return 0;
    return (rows.first['current_value'] as int?) ?? 0;
  }

  /// Upserts the "ورد القرآن" daily record for [date] with [quarters].
  Future<void> upsertQuranWirdRecord({
    required QuranWirdWorship worship,
    required DateTime date,
    required int quarters,
  }) async {
    final db = await _dbHelper.database;
    final dateStr = _dateStr(date);
    final completed = quarters >= worship.target ? 1 : 0;
    // Equivalent to INSERT ... ON CONFLICT(worship_id, date) DO UPDATE, written
    // as UPDATE-then-INSERT because UPSERT needs SQLite 3.24+, which older
    // Android system SQLite versions lack.
    await db.transaction((txn) async {
      final changed = await txn.rawUpdate(
        'UPDATE daily_records SET current_value = ?, target_value = ?, is_completed = ? '
        'WHERE worship_id = ? AND date = ?',
        [quarters, worship.target, completed, worship.id, dateStr],
      );
      if (changed == 0) {
        await txn.rawInsert(
          'INSERT OR IGNORE INTO daily_records'
          '(id, worship_id, date, is_completed, current_value, target_value) '
          'VALUES(?, ?, ?, ?, ?, ?)',
          [_uuid.v4(), worship.id, dateStr, completed, quarters, worship.target],
        );
      }
    });
  }
}
