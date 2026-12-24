import 'dart:convert';

import 'package:islamic_daily_tracker/data/datasources/local/azkar_local_datasource.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';

class AzkarRepositoryImpl implements AzkarRepository {
  final AzkarLocalDatasource _datasource;

  AzkarRepositoryImpl(this._datasource);

  @override
  Future<List<AzkarCategory>> getCategories() {
    return _datasource.getCategories();
  }

  @override
  Future<List<AzkarItem>> getItemsByCategory(String categoryId) {
    return _datasource.getItemsByCategory(categoryId);
  }

  @override
  Future<List<AzkarItem>> getAllItems() {
    return _datasource.getAllItems();
  }

  @override
  Future<void> updateItemCount(String itemId, int newCount) {
    return _datasource.updateItemCount(itemId, newCount);
  }

  @override
  Future<List<AzkarProgress>> getProgressByDate(DateTime date) {
    return _datasource.getProgressByDate(date);
  }

  @override
  Future<void> saveProgress(AzkarProgress progress) {
    return _datasource.saveProgress(progress);
  }

  @override
  Future<void> resetDailyProgress(DateTime date) {
    return _datasource.resetDailyProgress(date);
  }

  @override
  Future<int?> incrementItemCount(String itemId) =>
      _datasource.incrementItemCount(itemId);

  @override
  Future<void> resetCategoryCounts(String categoryId) =>
      _datasource.resetCategoryCounts(categoryId);

  @override
  Future<bool> ensureDailyReset(DateTime today) =>
      _datasource.ensureDailyReset(today);

  @override
  Future<TasbihState?> loadTasbihState() async {
    final raw = await _datasource.loadTasbihState();
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return TasbihState.fromJson(decoded);
    } catch (_) {
      // Corrupt value: start fresh.
    }
    return null;
  }

  @override
  Future<void> saveTasbihState(TasbihState state) =>
      _datasource.saveTasbihState(jsonEncode(state.toJson()));
}
