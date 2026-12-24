import 'package:islamic_daily_tracker/data/datasources/local/notes_local_datasource.dart';
import 'package:islamic_daily_tracker/data/models/note_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/notes_repository.dart';

class NotesRepositoryImpl implements NotesRepository {
  final NotesLocalDatasource _datasource;

  NotesRepositoryImpl(this._datasource);

  @override
  Future<List<NoteModel>> getNotes() => _datasource.getNotes();

  @override
  Future<void> saveNote(NoteModel note) => _datasource.saveNote(note);

  @override
  Future<void> deleteNote(String id) => _datasource.deleteNote(id);
}
