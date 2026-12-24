import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';

// Azkar Categories
final azkarCategoriesProvider = FutureProvider.autoDispose<List<AzkarCategory>>((ref) async {
  final repo = ref.watch(azkarRepositoryProvider);
  return repo.getCategories();
});

/// Items of one category with per-day counters.
///
/// Counter changes are applied to the state synchronously (optimistic UI) and
/// written to the database through a serial queue using an atomic SQL
/// increment, so fast repeated taps are never lost or double-counted.
class AzkarItemsNotifier
    extends AutoDisposeFamilyAsyncNotifier<List<AzkarItem>, String> {
  DateTime? _loadedDay;
  Future<void> _writeQueue = Future.value();

  AzkarRepository get _repo => ref.read(azkarRepositoryProvider);

  static DateTime _today() => AppDateUtils.getDateOnly(DateTime.now());

  @override
  Future<List<AzkarItem>> build(String categoryId) async {
    final repo = ref.watch(azkarRepositoryProvider);
    final today = _today();
    await repo.ensureDailyReset(today);
    _loadedDay = today;
    return repo.getItemsByCategory(categoryId);
  }

  /// Runs DB writes one after another, in tap order.
  Future<void> _enqueue(Future<void> Function() op) {
    final next = _writeQueue.then((_) => op());
    // Keep the queue alive even if one write fails.
    _writeQueue = next.catchError((_) {});
    return next;
  }

  /// If the day changed since the items were loaded, zero the counters in
  /// memory now and schedule the persistent reset before any further write.
  void _rollOverIfNewDay() {
    final today = _today();
    if (_loadedDay == null || _loadedDay == today) return;
    _loadedDay = today;
    final items = state.valueOrNull;
    if (items != null) {
      state = AsyncData([for (final i in items) i.copyWith(currentCount: 0)]);
    }
    _enqueue(() => _repo.ensureDailyReset(today));
  }

  void _replace(String itemId, AzkarItem Function(AzkarItem) update) {
    final items = state.valueOrNull;
    if (items == null) return;
    state = AsyncData([
      for (final i in items) i.id == itemId ? update(i) : i,
    ]);
  }

  /// Adds one repetition. Returns `true` only for the tap that completes the
  /// item (so callers can auto-advance exactly once).
  Future<bool> increment(String itemId) async {
    _rollOverIfNewDay();
    final items = state.valueOrNull;
    if (items == null) return false;
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return false;
    final item = items[idx];
    if (item.isCompleted) return false;

    final newCount = item.currentCount + 1;
    _replace(itemId, (i) => i.copyWith(currentCount: newCount));
    final completedNow = newCount >= item.repetitions;

    try {
      await _enqueue(() async {
        await _repo.incrementItemCount(itemId);
      });
    } catch (_) {
      // Resync with the database if the write failed.
      ref.invalidateSelf();
      return false;
    }
    return completedNow;
  }

  Future<void> reset(String itemId) async {
    _rollOverIfNewDay();
    _replace(itemId, (i) => i.copyWith(currentCount: 0));
    await _enqueue(() => _repo.updateItemCount(itemId, 0));
  }

  Future<void> resetAll() async {
    _rollOverIfNewDay();
    final items = state.valueOrNull;
    if (items != null) {
      state = AsyncData([for (final i in items) i.copyWith(currentCount: 0)]);
    }
    await _enqueue(() => _repo.resetCategoryCounts(arg));
  }
}

// Azkar Items by Category
final azkarItemsByCategoryProvider = AsyncNotifierProvider.autoDispose
    .family<AzkarItemsNotifier, List<AzkarItem>, String>(AzkarItemsNotifier.new);

// Category Progress Summary
class CategoryProgressSummary {
  final int totalItems;
  final int completedItems;
  final double percentage;

  const CategoryProgressSummary({
    required this.totalItems,
    required this.completedItems,
    required this.percentage,
  });
}

final categoryProgressProvider =
    FutureProvider.family.autoDispose<CategoryProgressSummary, String>((ref, categoryId) async {
  final items = await ref.watch(azkarItemsByCategoryProvider(categoryId).future);
  if (items.isEmpty) {
    return const CategoryProgressSummary(totalItems: 0, completedItems: 0, percentage: 0.0);
  }

  final completed = items.where((i) => i.isCompleted).length;
  final pct = (completed / items.length) * 100.0;
  return CategoryProgressSummary(
    totalItems: items.length,
    completedItems: completed,
    percentage: pct,
  );
});

// Azkar Actions
class AzkarActions {
  final Ref _ref;

  AzkarActions(this._ref);

  /// Returns `true` only for the tap that completes [item].
  Future<bool> incrementDhikr(AzkarItem item, String categoryId) {
    return _ref
        .read(azkarItemsByCategoryProvider(categoryId).notifier)
        .increment(item.id);
  }

  Future<void> resetDhikr(AzkarItem item, String categoryId) {
    return _ref
        .read(azkarItemsByCategoryProvider(categoryId).notifier)
        .reset(item.id);
  }

  Future<void> resetCategory(String categoryId) {
    return _ref
        .read(azkarItemsByCategoryProvider(categoryId).notifier)
        .resetAll();
  }
}

final azkarActionsProvider = Provider<AzkarActions>((ref) {
  return AzkarActions(ref);
});
