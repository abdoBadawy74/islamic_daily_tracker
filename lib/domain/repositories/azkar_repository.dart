import 'package:islamic_daily_tracker/data/models/azkar_model.dart';

abstract class AzkarRepository {
  Future<List<AzkarCategory>> getCategories();
  Future<List<AzkarItem>> getItemsByCategory(String categoryId);
  Future<List<AzkarItem>> getAllItems();
  Future<void> updateItemCount(String itemId, int newCount);
  Future<List<AzkarProgress>> getProgressByDate(DateTime date);
  Future<void> saveProgress(AzkarProgress progress);
  Future<void> resetDailyProgress(DateTime date);

  /// Atomic +1 capped at repetitions; returns the new count.
  Future<int?> incrementItemCount(String itemId);
  Future<void> resetCategoryCounts(String categoryId);

  /// Zeroes all counters once per day. Returns true if a reset happened.
  Future<bool> ensureDailyReset(DateTime today);

  Future<TasbihState?> loadTasbihState();
  Future<void> saveTasbihState(TasbihState state);
}
