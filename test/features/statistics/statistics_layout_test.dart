import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/prayer_status.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';
import 'package:islamic_daily_tracker/domain/repositories/quran_repository.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/calendar_history_screen.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/statistics_screen.dart';

import '../home/home_test_fakes.dart';

/// Quran repository with no data; only the read calls used by statistics.
class _EmptyQuranRepository implements QuranRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString();
    if (name.contains('getProgressByDateRange')) {
      return Future.value(<Never>[]);
    }
    if (name.contains('getTotalPagesRead')) return Future.value(0);
    return Future.value(null);
  }
}

/// Azkar repository with no saved tasbih.
class _EmptyAzkarRepository implements AzkarRepository {
  @override
  Future<TasbihState?> loadTasbihState() async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final today = AppDateUtils.getDateOnly(DateTime.now());

  List<Override> overrides() {
    final prayers = FakePrayerRepository();
    prayers.byKey['الفجر|${dayKey(today)}'] = PrayerStatus(
      id: 'p1',
      prayerName: 'الفجر',
      state: PrayerState.onTime,
      date: today,
    );
    final worships = FakeWorshipRepository(
      [
        worship(
          'nawafil',
          'النوافل والسنن الرواتب قبل وبعد الصلوات المفروضة',
          category: 'prayer',
        ),
        worship('mon', 'صيام الاثنين', seedKey: 'fast_monday'),
      ],
      seed: [
        DailyRecord(
          id: 'r1',
          worshipId: 'nawafil',
          date: today,
          isCompleted: true,
          currentValue: 1,
        ),
      ],
    );
    return [
      ...homeOverrides(
        worships: worships,
        prayers: prayers,
        selectedDate: today,
      ),
      quranRepositoryProvider.overrideWithValue(_EmptyQuranRepository()),
      azkarRepositoryProvider.overrideWithValue(_EmptyAzkarRepository()),
    ];
  }

  Widget scaled(Widget child) => ProviderScope(
    overrides: overrides(),
    child: MaterialApp(
      builder: (context, w) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(1.4)),
        child: Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
      home: child,
    ),
  );


  testWidgets('statistics and history render at 1.4x without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(scaled(const StatisticsScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Today's logged Fajr shows in the 7-day grid.
    expect(find.byKey(const ValueKey('habit-onTime-today')), findsOneWidget);

    await tester.pumpWidget(scaled(const CalendarHistoryScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('النوافل والسنن الرواتب قبل وبعد الصلوات المفروضة'), findsOneWidget);
    // Monday fast only listed on Mondays.
    expect(
      find.text('صيام الاثنين'),
      today.weekday == DateTime.monday ? findsOneWidget : findsNothing,
    );

    // RTL: previous day on the right pointing right; next disabled today.
    final prev = find.byKey(const ValueKey('history-prev'));
    final next = find.byKey(const ValueKey('history-next'));
    expect(tester.getCenter(prev).dx, greaterThan(tester.getCenter(next).dx));
    expect(
      tester.widget<FaIcon>(find.descendant(of: prev, matching: find.byType(FaIcon))).icon,
      FontAwesomeIcons.chevronRight.data,
    );
    expect(tester.widget<IconButton>(next).onPressed, isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
