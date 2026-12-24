import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/data/datasources/local/notes_local_datasource.dart';
import 'package:islamic_daily_tracker/data/models/note_model.dart';
import 'package:islamic_daily_tracker/data/repositories/notes_repository_impl.dart';
import 'package:islamic_daily_tracker/domain/repositories/notes_repository.dart';
import 'package:uuid/uuid.dart';

// Wiring (kept in the feature; no raw SQL in providers).
final notesDatasourceProvider = Provider<NotesLocalDatasource>((ref) {
  return NotesLocalDatasource(ref.watch(databaseHelperProvider));
});

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  return NotesRepositoryImpl(ref.watch(notesDatasourceProvider));
});

final notesProvider = FutureProvider.autoDispose<List<NoteModel>>((ref) async {
  return ref.watch(notesRepositoryProvider).getNotes();
});

class NotesController {
  final Ref _ref;
  final _uuid = const Uuid();

  NotesController(this._ref);

  /// True if there is something to save (title or content).
  static bool hasContent(String title, String content) =>
      title.trim().isNotEmpty || content.trim().isNotEmpty;

  Future<void> saveNote({
    String? existingId,
    required String title,
    required String content,
    DateTime? createdAt,
  }) async {
    final now = DateTime.now();
    final note = NoteModel(
      id: existingId ?? _uuid.v4(),
      title: title.trim(),
      content: content.trim(),
      createdAt: createdAt ?? now,
      updatedAt: now,
    );
    await _ref.read(notesRepositoryProvider).saveNote(note);
    _ref.invalidate(notesProvider);
  }

  Future<void> deleteNote(String id) async {
    await _ref.read(notesRepositoryProvider).deleteNote(id);
    _ref.invalidate(notesProvider);
  }
}

final notesControllerProvider = Provider<NotesController>((ref) {
  return NotesController(ref);
});
