import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/prayer_category_screen.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

import 'home_test_fakes.dart';

/// Targets must not move when the user logs something, including on days
/// before the worship was added (e.g. back-filling after installing).
void main() {
  final day = DateTime(2026, 12, 21); // 12 Rajab 1448
  final installed = AppDateUtils.addDays(day, 1);
  final daysInMonth = AppDateUtils.hijriOf(day).lengthOfMonth;

  testWidgets('logging a day before created_at keeps the monthly target', (
    tester,
  ) async {
    final repo = FakeWorshipRepository([
      worship(
        'j',
        'الصلاة في جماعة',
        type: WorshipType.counter,
        category: 'prayer',
        target: 5,
        createdAt: installed,
      ),
      worship('d', 'صلاة الضحى', category: 'prayer', createdAt: installed),
    ]);
    await tester.pumpWidget(
      wrapApp(
        const PrayerCategoryScreen(),
        homeOverrides(worships: repo, selectedDate: day),
      ),
    );
    await tester.pumpAndSettle();

    final target = daysInMonth * 5;
    expect(find.text('شهر رجب: 0 / $target'), findsOneWidget);
    expect(find.text('شهر رجب: 0 / $daysInMonth يوم'), findsOneWidget);

    for (var i = 1; i <= 5; i++) {
      await tester.tap(find.byKey(const ValueKey('worship-increment')));
      await tester.pumpAndSettle();
      expect(find.text('شهر رجب: $i / $target'), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('worship-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('شهر رجب: 1 / $daysInMonth يوم'), findsOneWidget);
  });

  test('the daily total does not grow as worships are completed', () async {
    final list = [
      worship('a', 'أ', category: 'general', createdAt: installed),
      worship('b', 'ب', category: 'general', createdAt: installed),
    ];
    final container = ProviderContainer(
      overrides: homeOverrides(
        worships: FakeWorshipRepository(list),
        selectedDate: day,
      ),
    );
    addTearDown(container.dispose);
    container.listen(dailyProgressProvider, (_, _) {});
    await container.read(activeWorshipsProvider.future);
    await container.read(dailyRecordsProvider.future);
    expect(container.read(dailyProgressProvider).totalCount, 2);

    await container
        .read(homeActionsProvider)
        .toggleBooleanWorship(list.first, null);
    await container.read(dailyRecordsProvider.future);
    expect(container.read(dailyProgressProvider).totalCount, 2);
    expect(container.read(dailyProgressProvider).completedCount, 1);
  });
}
