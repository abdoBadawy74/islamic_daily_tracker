import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/quran_progress.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';
import 'package:islamic_daily_tracker/features/statistics/domain/commitment_calculator.dart';
import 'package:islamic_daily_tracker/features/statistics/providers/statistics_providers.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';

import '../../quran_actions_test.dart' show FakeQuranRepository;
import '../home/home_test_fakes.dart';

class _AzkarRepo implements AzkarRepository {
  TasbihState? state;
  _AzkarRepo([this.state]);
  @override
  Future<TasbihState?> loadTasbihState() async => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DateTime _greg(int y, int m, int d) =>
    AppDateUtils.getDateOnly(HijriCalendar().hijriToGregorian(y, m, d));

DailyRecord _rec(String id, DateTime day, int value) => DailyRecord(
  id: '$id-$day',
  worshipId: id,
  date: day,
  isCompleted: true,
  currentValue: value,
  targetValue: 1,
);

void main() {
  final today = AppDateUtils.getDateOnly(DateTime.now());

  ProviderContainer make(
    FakeWorshipRepository worships, {
    FakeQuranRepository? quran,
    TasbihState? tasbih,
    DateTime? date,
  }) {
    final c = ProviderContainer(
      overrides: [
        ...homeOverrides(worships: worships, selectedDate: date ?? today),
        quranRepositoryProvider.overrideWithValue(
          quran ?? FakeQuranRepository(),
        ),
        azkarRepositoryProvider.overrideWithValue(_AzkarRepo(tasbih)),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('ورد القرآن logged on the home screen', () {
    final wird = worship(
      'w1',
      'ورد القرآن',
      type: WorshipType.quantity,
      category: 'quran',
      target: 4,
      seedKey: 'quran_wird',
    );

    test('reaches the Quran total and can be lowered again', () async {
      final quran = FakeQuranRepository()
        ..wird = const QuranWirdWorship(id: 'w1', target: 4);
      final c = make(FakeWorshipRepository([wird]), quran: quran);
      final actions = c.read(homeActionsProvider);
      c.listen(totalPagesReadProvider, (_, _) {});
      expect(await c.read(totalPagesReadProvider.future), 0);

      await actions.updateQuantityWorship(wird, null, 4);
      expect(await c.read(totalPagesReadProvider.future), 4);

      await actions.updateQuantityWorship(wird, null, 1);
      expect(await c.read(totalPagesReadProvider.future), 1);
      expect((await quran.getProgressByDate(today))!.dailyTarget, 4);
    });

    test('is written to the selected day and keeps the surah', () async {
      final day = AppDateUtils.addDays(today, -3);
      final quran = FakeQuranRepository()
        ..wird = const QuranWirdWorship(id: 'w1', target: 4);
      await quran.saveProgress(
        QuranProgress(
          id: 'q',
          date: day,
          pagesRead: 4,
          surahNumber: 2,
          lastSurahName: 'البقرة',
        ),
      );
      final c = make(FakeWorshipRepository([wird]), quran: quran, date: day);
      await c.read(homeActionsProvider).updateQuantityWorship(wird, null, 2);
      final row = (await quran.getProgressByDate(day))!;
      expect(row.pagesRead, 2);
      expect(row.lastSurahName, 'البقرة');
      expect(await quran.getProgressByDate(today), isNull);
    });

    test('other quantities do not touch the Quran log', () async {
      final book = worship(
        'b',
        'قراءة كتاب',
        type: WorshipType.quantity,
        category: 'knowledge',
        target: 4,
      );
      final quran = FakeQuranRepository()
        ..wird = const QuranWirdWorship(id: 'w1', target: 4);
      final c = make(FakeWorshipRepository([wird, book]), quran: quran);
      await c.read(homeActionsProvider).updateQuantityWorship(book, null, 3);
      expect(quran.rows, isEmpty);
    });
  });

  test('tasbih stats count dhikr and the tasbih, not prayers', () async {
    final yesterday = AppDateUtils.addDays(today, -1);
    final c = make(
      FakeWorshipRepository(
        [
          worship(
            'row',
            'الصف الأول',
            type: WorshipType.counter,
            category: 'prayer',
            target: 5,
          ),
          worship(
            'ist',
            'الاستغفار',
            type: WorshipType.counter,
            category: 'azkar',
            target: 100,
          ),
        ],
        seed: [_rec('row', today, 5), _rec('ist', today, 10)],
      ),
      tasbih: TasbihState.fromJson({
        'todayTotal': 33,
        'totalDate': dayKey(today),
        'dailyTotals': {dayKey(yesterday): 7},
      }),
    );
    final day = await c.read(spiritualJourneyOverviewProvider.future);
    expect(day.todayTasbihCount, 43);
    // The default range is the last 7 days.
    final week = await c.read(overallWorshipStatsProvider.future);
    expect(week.totalDhikrCount, 50);
  });

  group('fasting days', () {
    final white = worship('wd', 'الأيام القمرية', seedKey: 'fast_white_days');
    final special = worship(
      'sp',
      'الأيام الخاصة (عاشوراء وغيرها)',
      seedKey: 'fast_special_days',
    );

    test('white days are offered exactly on the days that count', () {
      for (var d = 1; d <= 29; d++) {
        final day = _greg(1448, 7, d);
        expect(
          WorshipSchedule.visibleInFastingScreen(white, day),
          WorshipSchedule.ruleApplies(white, day),
          reason: '$d Rajab',
        );
      }
    });

    test('every special day that can be ticked is counted', () async {
      // Six of Shawwal fasted late in the month.
      final days = [for (var d = 10; d <= 15; d++) _greg(1448, 10, d)];
      Future<HijriMonthlyWorshipStat> stat(int ticks) async {
        final c = make(
          FakeWorshipRepository(
            [special],
            seed: [for (final d in days.take(ticks)) _rec('sp', d, 1)],
          ),
          date: days.last,
        );
        c.listen(hijriMonthlyStatsProvider, (_, _) {});
        final s = await c.read(hijriMonthlyStatsProvider.future);
        return s.byWorship['sp']!;
      }

      expect((await stat(1)).completedDays, 1);
      expect((await stat(1)).applicableDays, 6);
      expect((await stat(6)).completedDays, 6);
      expect((await stat(6)).applicableDays, 6);
    });
  });

  test('one tick before installing is not a successful day', () {
    final installed = DateTime(2026, 12, 20);
    final before = DateTime(2026, 12, 18);
    final list = [
      for (final id in ['a', 'b', 'c', 'd'])
        worship(id, 'عبادة $id', category: 'general', createdAt: installed),
    ];
    const calc = CommitmentCalculator();
    int successful(List<String> done, {List<WorshipModel>? worships}) =>
        calc.successfulDays(
          worships: worships ?? list,
          days: [before],
          recordIndex: CommitmentCalculator.indexRecords([
            for (final id in done) _rec(id, before, 1),
          ]),
        );
    expect(successful(['a']), 0);
    expect(successful(['a', 'b', 'c']), 1);

    // A worship added later must not undo an earlier successful day.
    final after = DateTime(2026, 12, 21);
    expect(
      calc.successfulDays(
        worships: [
          ...list,
          for (final id in ['x', 'y', 'z'])
            worship(
              id,
              id,
              category: 'general',
              createdAt: DateTime(2026, 12, 23),
            ),
        ],
        days: [after],
        recordIndex: CommitmentCalculator.indexRecords([
          for (final id in ['a', 'b', 'c']) _rec(id, after, 1),
        ]),
      ),
      1,
    );
  });
}
