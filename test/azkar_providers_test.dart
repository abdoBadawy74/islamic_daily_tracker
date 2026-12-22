import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';
import 'package:islamic_daily_tracker/features/azkar/providers/azkar_providers.dart';

/// In-memory AzkarRepository mimicking the SQL semantics.
class FakeAzkarRepository implements AzkarRepository {
  final Map<String, AzkarItem> items;
  String? lastResetDate;
  int resetCalls = 0;
  int incrementCalls = 0;
  TasbihState? tasbih;

  FakeAzkarRepository(List<AzkarItem> seed, {this.lastResetDate})
      : items = {for (final i in seed) i.id: i};

  static String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<bool> ensureDailyReset(DateTime today) async {
    if (lastResetDate == _d(today)) return false;
    resetCalls++;
    items.updateAll((_, v) => v.copyWith(currentCount: 0));
    lastResetDate = _d(today);
    return true;
  }

  @override
  Future<int?> incrementItemCount(String itemId) async {
    incrementCalls++;
    // Simulate DB latency so taps overlap.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final i = items[itemId];
    if (i == null) return null;
    final next = (i.currentCount + 1).clamp(0, i.repetitions);
    items[itemId] = i.copyWith(currentCount: next);
    return next;
  }

  @override
  Future<List<AzkarItem>> getItemsByCategory(String categoryId) async =>
      items.values.where((i) => i.categoryId == categoryId).toList();

  @override
  Future<void> updateItemCount(String itemId, int newCount) async {
    items[itemId] = items[itemId]!.copyWith(currentCount: newCount);
  }

  @override
  Future<void> resetCategoryCounts(String categoryId) async {
    items.updateAll((_, v) =>
        v.categoryId == categoryId ? v.copyWith(currentCount: 0) : v);
  }

  @override
  Future<TasbihState?> loadTasbihState() async => tasbih;

  @override
  Future<void> saveTasbihState(TasbihState state) async => tasbih = state;

  @override
  Future<List<AzkarCategory>> getCategories() async => const [];

  @override
  Future<List<AzkarItem>> getAllItems() async => items.values.toList();

  @override
  Future<List<AzkarProgress>> getProgressByDate(DateTime date) async =>
      const [];

  @override
  Future<void> saveProgress(AzkarProgress progress) async {}

  @override
  Future<void> resetDailyProgress(DateTime date) async {}
}

void main() {
  const cat = 'morning';

  ProviderContainer makeContainer(FakeAzkarRepository repo) {
    final c = ProviderContainer(overrides: [
      azkarRepositoryProvider.overrideWithValue(repo),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('counters from a previous day are reset when loading', () async {
    final repo = FakeAzkarRepository(
      [
        const AzkarItem(
            id: 'a', categoryId: cat, text: 'x', repetitions: 3, currentCount: 3),
      ],
      lastResetDate: '2000-01-01',
    );
    final c = makeContainer(repo);
    final sub = c.listen(azkarItemsByCategoryProvider(cat), (_, _) {});
    final items = await c.read(azkarItemsByCategoryProvider(cat).future);
    expect(items.single.currentCount, 0);
    expect(repo.resetCalls, 1);
    sub.close();
  });

  test('fast taps: every tap counts once, capped, completion reported once',
      () async {
    final repo = FakeAzkarRepository([
      const AzkarItem(id: 'a', categoryId: cat, text: 'x', repetitions: 3),
    ]);
    final c = makeContainer(repo);
    final sub = c.listen(azkarItemsByCategoryProvider(cat), (_, _) {});
    await c.read(azkarItemsByCategoryProvider(cat).future);
    final actions = c.read(azkarActionsProvider);
    const item = AzkarItem(id: 'a', categoryId: cat, text: 'x', repetitions: 3);

    // Five taps without awaiting in between (as a fast user would).
    final results = await Future.wait([
      for (var i = 0; i < 5; i++) actions.incrementDhikr(item, cat),
    ]);

    expect(results.where((r) => r).length, 1, reason: 'one completion');
    expect(results[2], isTrue, reason: 'third tap completes');
    expect(repo.items['a']!.currentCount, 3);
    expect(repo.incrementCalls, 3, reason: 'taps after completion ignored');
    final state = c.read(azkarItemsByCategoryProvider(cat)).value!;
    expect(state.single.currentCount, 3);
    sub.close();
  });

  test('optimistic update is visible before the DB write finishes', () async {
    final repo = FakeAzkarRepository([
      const AzkarItem(id: 'a', categoryId: cat, text: 'x', repetitions: 10),
    ]);
    final c = makeContainer(repo);
    final sub = c.listen(azkarItemsByCategoryProvider(cat), (_, _) {});
    await c.read(azkarItemsByCategoryProvider(cat).future);
    final f = c
        .read(azkarActionsProvider)
        .incrementDhikr(repo.items['a']!, cat);
    expect(c.read(azkarItemsByCategoryProvider(cat)).value!.single.currentCount,
        1);
    await f;
    sub.close();
  });

  test('reset and resetCategory zero the counters', () async {
    final repo = FakeAzkarRepository([
      const AzkarItem(
          id: 'a', categoryId: cat, text: 'x', repetitions: 5, currentCount: 2),
      const AzkarItem(
          id: 'b', categoryId: cat, text: 'y', repetitions: 5, currentCount: 4),
    ], lastResetDate: FakeAzkarRepository._d(DateTime.now()));
    final c = makeContainer(repo);
    final sub = c.listen(azkarItemsByCategoryProvider(cat), (_, _) {});
    await c.read(azkarItemsByCategoryProvider(cat).future);
    final actions = c.read(azkarActionsProvider);

    await actions.resetDhikr(repo.items['a']!, cat);
    expect(repo.items['a']!.currentCount, 0);
    expect(repo.items['b']!.currentCount, 4);

    await actions.resetCategory(cat);
    expect(repo.items['b']!.currentCount, 0);
    expect(
      c.read(azkarItemsByCategoryProvider(cat)).value!.every((i) => i.currentCount == 0),
      isTrue,
    );
    sub.close();
  });

  test('TasbihState JSON round-trip', () {
    const s = TasbihState(
      counter: 12,
      target: 33,
      activeDhikr: 'سبحان الله',
      hapticEnabled: false,
      customDhikr: ['ذكر خاص'],
      todayTotal: 50,
      totalDate: '2026-12-22',
    );
    final r = TasbihState.fromJson(s.toJson());
    expect(r.counter, 12);
    expect(r.target, 33);
    expect(r.activeDhikr, 'سبحان الله');
    expect(r.hapticEnabled, isFalse);
    expect(r.customDhikr, ['ذكر خاص']);
    expect(r.todayTotal, 50);
    expect(r.totalDate, '2026-12-22');
  });
}
