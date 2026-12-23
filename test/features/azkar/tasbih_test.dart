import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/electronic_tasbih_screen.dart';

class _Repo implements AzkarRepository {
  TasbihState? tasbih;
  @override
  Future<TasbihState?> loadTasbihState() async => tasbih;
  @override
  Future<void> saveTasbihState(TasbihState state) async => tasbih = state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('tapping the ring 3 times persists the count', (t) async {
    final repo = _Repo();
    Widget app() => ProviderScope(
      overrides: [azkarRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ElectronicTasbihScreen(),
        ),
      ),
    );
    await t.pumpWidget(app());
    await t.pumpAndSettle();

    final ring = find.byType(CircularProgressIndicator).first;
    for (var i = 0; i < 3; i++) {
      await t.tap(ring, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 80));
    }
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('3'), findsWidgets);
    expect(repo.tasbih?.counter, 3);
    expect(repo.tasbih?.dailyTotals.values, [3], reason: 'feeds the stats');

    // Reopen: count restored.
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    expect(find.text('3'), findsWidgets);
  });
}
