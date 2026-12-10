import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/data/models/note_model.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

final notesProvider = FutureProvider.autoDispose<List<NoteModel>>((ref) async {
  final db = await DatabaseHelper().database;
  final rows = await db.query('notes', orderBy: 'updated_at DESC');
  return rows.map((r) => NoteModel.fromMap(r)).toList();
});

class NotesController {
  final Ref _ref;
  final _uuid = const Uuid();

  NotesController(this._ref);

  Future<void> saveNote({
    String? existingId,
    required String title,
    required String content,
    DateTime? createdAt,
  }) async {
    final db = await DatabaseHelper().database;
    final now = DateTime.now();
    final note = NoteModel(
      id: existingId ?? _uuid.v4(),
      title: title.trim(),
      content: content.trim(),
      createdAt: createdAt ?? now,
      updatedAt: now,
    );
    await db.insert(
      'notes',
      note.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _ref.invalidate(notesProvider);
  }

  Future<void> deleteNote(String id) async {
    final db = await DatabaseHelper().database;
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
    _ref.invalidate(notesProvider);
  }
}

final notesControllerProvider = Provider<NotesController>((ref) {
  return NotesController(ref);
});
