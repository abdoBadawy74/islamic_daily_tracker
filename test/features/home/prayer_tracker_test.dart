import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/prayer_status.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/prayer_tracker_widget.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

import 'home_test_fakes.dart';

void main() {
  final today = AppDateUtils.getDateOnly(DateTime.now());

  Future<FakePrayerRepository> pump(WidgetTester tester) async {
    final prayers = FakePrayerRepository();
    await tester.pumpWidget(
      wrapApp(
        const SingleChildScrollView(child: PrayerTrackerWidget()),
        homeOverrides(
          worships: FakeWorshipRepository([]),
          prayers: prayers,
          selectedDate: today,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prayers;
  }

  PrayerState? stored(FakePrayerRepository r, String name) =>
      r.byKey['$name|${dayKey(today)}']?.state;

  testWidgets('tapping a prayer opens a status sheet; a choice saves & closes', (
    tester,
  ) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const ValueKey('prayer-chip-fajr')));
    await tester.pumpAndSettle();
    expect(find.text('صلاة الفجر'), findsOneWidget);
    expect(find.text('في وقتها'), findsWidgets);
    expect(find.text('قضاء / متأخرة'), findsOneWidget);
    expect(find.text('فاتتني'), findsOneWidget);
    // Nothing recorded yet: no "clear" option.
    expect(find.byKey(const ValueKey('prayer-status-clear')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('prayer-status-onTime')));
    await tester.pumpAndSettle();
    expect(find.byType(PrayerStatusSheet), findsNothing, reason: 'closed');
    expect(stored(repo, 'الفجر'), PrayerState.onTime);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('prayer-chip-fajr')),
        matching: find.text('في وقتها'),
      ),
      findsOneWidget,
    );
    expect(find.text('1 / 5'), findsOneWidget);
  });

  testWidgets('current status is highlighted; late, missed and clear work', (
    tester,
  ) async {
    final repo = await pump(tester);
    Future<void> choose(String chip, String option) async {
      await tester.tap(find.byKey(ValueKey('prayer-chip-$chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('prayer-status-$option')));
      await tester.pumpAndSettle();
    }

    await choose('asr', 'late');
    expect(stored(repo, 'العصر'), PrayerState.late_);

    await tester.tap(find.byKey(const ValueKey('prayer-chip-asr')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('prayer-status-late')),
        matching: find.text('الحالية'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('prayer-status-missed')));
    await tester.pumpAndSettle();
    expect(stored(repo, 'العصر'), PrayerState.missed);

    await choose('asr', 'clear');
    expect(stored(repo, 'العصر'), PrayerState.notRecorded);
    expect(find.text('0 / 5'), findsOneWidget);
  });

  test('future dates cannot be logged', () async {
    final prayers = FakePrayerRepository();
    final container = ProviderContainer(
      overrides: homeOverrides(
        worships: FakeWorshipRepository([]),
        prayers: prayers,
        selectedDate: AppDateUtils.addDays(today, 1),
      ),
    );
    addTearDown(container.dispose);
    await container
        .read(homeActionsProvider)
        .setPrayerStatus(
          PrayerStatus(
            id: '',
            prayerName: 'الفجر',
            state: PrayerState.notRecorded,
            date: AppDateUtils.addDays(today, 1),
          ),
          PrayerState.onTime,
        );
    expect(prayers.byKey, isEmpty);
  });
}
