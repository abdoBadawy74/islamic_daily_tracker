import 'package:islamic_daily_tracker/data/models/note_model.dart';

abstract class NotesRepository {
  /// All notes, most recently updated first.
  Future<List<NoteModel>> getNotes();

  /// Inserts or replaces a note (by id).
  Future<void> saveNote(NoteModel note);

  Future<void> deleteNote(String id);
}
