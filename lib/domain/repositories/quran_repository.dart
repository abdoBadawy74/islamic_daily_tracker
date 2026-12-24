import 'package:islamic_daily_tracker/data/models/quran_progress.dart';

abstract class QuranRepository {
  Future<QuranProgress?> getProgressByDate(DateTime date);
  Future<void> saveProgress(QuranProgress progress);
  Future<List<QuranProgress>> getProgressByDateRange(DateTime start, DateTime end);
  Future<int> getTotalPagesRead();

  /// Last reading position, persisted across days.
  Future<QuranLastPosition?> getLastPosition();
  Future<void> saveLastPosition(QuranLastPosition position);

  /// The home "ورد القرآن" worship, if present.
  Future<QuranWirdWorship?> getQuranWirdWorship();
  Future<int> getQuranWirdValue(String worshipId, DateTime date);
  Future<void> upsertQuranWirdRecord({
    required QuranWirdWorship worship,
    required DateTime date,
    required int quarters,
  });
}
