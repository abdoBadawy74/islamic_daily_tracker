import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/data/models/note_model.dart';
import 'package:sqflite/sqflite.dart';

class NotesLocalDatasource {
  final DatabaseHelper _dbHelper;

  NotesLocalDatasource(this._dbHelper);

  Future<List<NoteModel>> getNotes() async {
    final db = await _dbHelper.database;
    final rows = await db.query('notes', orderBy: 'updated_at DESC');
    return rows.map(NoteModel.fromMap).toList();
  }

  Future<void> saveNote(NoteModel note) async {
    final db = await _dbHelper.database;
    await db.insert(
      'notes',
      note.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteNote(String id) async {
    final db = await _dbHelper.database;
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
  }
}
