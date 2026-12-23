import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/fasting_category_screen.dart';

import 'home_test_fakes.dart';

DateTime _greg(int y, int m, int d) =>
    AppDateUtils.getDateOnly(HijriCalendar().hijriToGregorian(y, m, d));

Finder _cardToggle(String name) => find.descendant(
  of: find.ancestor(
    of: find.text(name),
    matching: find.byWidgetPredicate(
      (w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('worship-card-'),
    ),
  ),
  matching: find.byKey(const ValueKey('worship-toggle')),
);

void main() {
  // 21 Dec 2026 = Monday, 12 Rajab 1448 (4 Mondays in Rajab 1448).
  final monday = DateTime(2026, 12, 21);

  Future<FakeWorshipRepository> pump(
    WidgetTester tester,
    DateTime date,
    List<WorshipModel> worships,
  ) async {
    final repo = FakeWorshipRepository(worships);
    await tester.pumpWidget(
      wrapApp(
        const FastingCategoryScreen(),
        homeOverrides(worships: repo, selectedDate: date),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('Monday fast: tap logs the day and the Hijri counter updates', (
    tester,
  ) async {
    final repo = await pump(tester, monday, [
      worship('mon', 'صيام الاثنين', seedKey: 'fast_monday'),
      worship('thu', 'صيام الخميس', seedKey: 'fast_thursday'),
    ]);

    expect(find.text('صيام الاثنين'), findsOneWidget);
    expect(find.text('صيام الخميس'), findsNothing, reason: 'Thursday only');
    expect(find.text('شهر رجب: 0 / 4 يوم'), findsOneWidget);

    await tester.tap(_cardToggle('صيام الاثنين'));
    await tester.pumpAndSettle();
    expect(repo.recordFor('mon', monday)?.isCompleted, isTrue);
    expect(find.text('شهر رجب: 1 / 4 يوم'), findsOneWidget);

    // Tapping again un-logs it and the counter follows.
    await tester.tap(_cardToggle('صيام الاثنين'));
    await tester.pumpAndSettle();
    expect(repo.recordFor('mon', monday)?.isCompleted, isFalse);
    expect(find.text('شهر رجب: 0 / 4 يوم'), findsOneWidget);
  });

  testWidgets('a fasting counter is a monthly days goal, one fast per day', (
    tester,
  ) async {
    final repo = await pump(tester, monday, [
      worship('qada', 'قضاء رمضان', type: WorshipType.counter, target: 6),
    ]);

    // No "0 / 100"-style daily stepper; a single toggle and a days goal.
    expect(find.byKey(const ValueKey('worship-increment')), findsNothing);
    expect(find.text('شهر رجب: 0 / 6 يوم'), findsOneWidget);

    await tester.tap(_cardToggle('قضاء رمضان'));
    await tester.pumpAndSettle();
    expect(repo.recordFor('qada', monday)?.currentValue, 1);
    expect(find.text('شهر رجب: 1 / 6 يوم'), findsOneWidget);

    // Another day in the same Hijri month adds up.
    await tester.pumpWidget(const SizedBox());
    final tuesday = AppDateUtils.addDays(monday, 1);
    await tester.pumpWidget(
      wrapApp(
        const FastingCategoryScreen(),
        homeOverrides(worships: repo, selectedDate: tuesday),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('شهر رجب: 1 / 6 يوم'), findsOneWidget);
    await tester.tap(_cardToggle('قضاء رمضان'));
    await tester.pumpAndSettle();
    expect(find.text('شهر رجب: 2 / 6 يوم'), findsOneWidget);
  });

  testWidgets('white days are offered and counted on 13-15', (
    tester,
  ) async {
    final d13 = _greg(1448, 7, 13);
    final repo = await pump(tester, d13, [
      worship('wd', 'الأيام القمرية', seedKey: 'fast_white_days'),
    ]);
    expect(find.text('الأيام القمرية (13)'), findsOneWidget);
    expect(find.text('شهر رجب: 0 / 3 يوم'), findsOneWidget);
    await tester.tap(_cardToggle('الأيام القمرية'));
    await tester.pumpAndSettle();
    expect(repo.recordFor('wd', d13)?.isCompleted, isTrue);
    expect(find.text('شهر رجب: 1 / 3 يوم'), findsOneWidget);
  });

  testWidgets('Eid al-Adha: nothing to fast, the reason is shown', (
    tester,
  ) async {
    final eid = _greg(1448, 12, 10);
    await pump(tester, eid, [
      worship('mon', 'صيام الاثنين', seedKey: 'fast_monday'),
      worship('sp', 'الأيام الخاصة (عاشوراء وغيرها)', seedKey: 'fast_special_days'),
      worship('daily', 'صيام تطوع'),
    ]);
    expect(find.textContaining('يوم عيد الأضحى'), findsOneWidget);
    expect(find.text('لا صيام في هذا اليوم'), findsOneWidget);
    expect(find.text('صيام تطوع'), findsNothing);
  });

  testWidgets('Ramadan: the obligatory fast replaces voluntary ones', (
    tester,
  ) async {
    var d = _greg(1448, 9, 1);
    while (d.weekday != DateTime.monday) {
      d = AppDateUtils.addDays(d, 1);
    }
    await pump(tester, d, [
      worship('mon', 'صيام الاثنين', seedKey: 'fast_monday'),
      worship('rf', 'الصيام', seedKey: 'ramadan_fasting'),
    ]);
    expect(find.text('صيام الاثنين'), findsNothing);
    expect(find.text('صيام شهر رمضان'), findsOneWidget);
    final len = AppDateUtils.hijriOf(d).lengthOfMonth;
    expect(find.text('شهر رمضان: 0 / $len يوم'), findsOneWidget);
  });

  testWidgets('custom fasts show every day, a weekday-named one on its day', (
    tester,
  ) async {
    final list = [
      worship('a', '.'),
      worship('b', 'يوم'),
      worship('c', 'الاثنين'),
    ];
    await pump(tester, AppDateUtils.addDays(monday, 2), list);
    expect(find.text('.'), findsOneWidget);
    expect(find.text('يوم'), findsOneWidget);
    expect(find.text('الاثنين'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, monday, list);
    expect(find.text('الاثنين'), findsOneWidget);
  });
}
