import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/prayer_status.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/statistics/domain/commitment_calculator.dart';

enum StatsPeriod { today, week, month, custom }

class DateRange {
  final DateTime start;
  final DateTime end;
  final StatsPeriod period;

  const DateRange({
    required this.start,
    required this.end,
    required this.period,
  });
}

// Current Selected Stats Period
final statsPeriodProvider = StateProvider<StatsPeriod>(
  (ref) => StatsPeriod.week,
);

// Custom date range state if custom period selected
final customDateRangeProvider = StateProvider<DateTimeRange?>((ref) => null);

// Computed effective date range. Depends on [todayProvider] so "last 7 days"
// follows the calendar after midnight / resume (#20). DST-safe (#18).
final effectiveDateRangeProvider = Provider<DateRange>((ref) {
  final period = ref.watch(statsPeriodProvider);
  final customRange = ref.watch(customDateRangeProvider);
  final today = ref.watch(todayProvider);

  switch (period) {
    case StatsPeriod.today:
      return DateRange(start: today, end: today, period: period);
    case StatsPeriod.week:
      return DateRange(
        start: AppDateUtils.addDays(today, -6),
        end: today,
        period: period,
      );
    case StatsPeriod.month:
      return DateRange(
        start: AppDateUtils.addDays(today, -29),
        end: today,
        period: period,
      );
    case StatsPeriod.custom:
      if (customRange != null) {
        final end = AppDateUtils.getDateOnly(customRange.end);
        return DateRange(
          start: AppDateUtils.getDateOnly(customRange.start),
          end: AppDateUtils.isFuture(end, now: today) ? today : end,
          period: period,
        );
      }
      return DateRange(
        start: AppDateUtils.addDays(today, -6),
        end: today,
        period: period,
      );
  }
});

// Prayer Statistics Provider
class PrayerStatsResult {
  final int onTimeCount;
  final int lateCount;
  final int missedCount;
  final int totalRecorded;
  final double onTimePercentage;

  const PrayerStatsResult({
    required this.onTimeCount,
    required this.lateCount,
    required this.missedCount,
    required this.totalRecorded,
    required this.onTimePercentage,
  });
}

final prayerStatsProvider = FutureProvider.autoDispose<PrayerStatsResult>((
  ref,
) async {
  final repo = ref.watch(prayerRepositoryProvider);
  final range = ref.watch(effectiveDateRangeProvider);
  final stats = await repo.getPrayerStatistics(range.start, range.end);

  return PrayerStatsResult(
    onTimeCount: stats['onTimeCount'] as int? ?? 0,
    lateCount: stats['lateCount'] as int? ?? 0,
    missedCount: stats['missedCount'] as int? ?? 0,
    totalRecorded: stats['totalRecorded'] as int? ?? 0,
    onTimePercentage: (stats['onTimePercentage'] as num?)?.toDouble() ?? 0.0,
  );
});

// 7-Day Prayer Grid Item (matching screenshot 2)
class DayPrayerGridItem {
  final DateTime date;
  final String dayNameAr;
  final String dayNameShort;
  final bool isToday;
  final Map<String, PrayerState> prayers; // 'الفجر', 'الظهر', etc.

  const DayPrayerGridItem({
    required this.date,
    required this.dayNameAr,
    required this.dayNameShort,
    required this.isToday,
    required this.prayers,
  });
}

final last7DaysPrayerGridProvider =
    FutureProvider.autoDispose<List<DayPrayerGridItem>>((ref) async {
      final prayerRepo = ref.watch(prayerRepositoryProvider);
      final today = ref.watch(todayProvider);

      final List<DayPrayerGridItem> result = [];
      final shortDays = [
        'الإثنين',
        'الثلاثاء',
        'الأربعاء',
        'الخميس',
        'الجمعة',
        'السبت',
        'الأحد',
      ];

      for (int i = 6; i >= 0; i--) {
        final d = AppDateUtils.addDays(today, -i);
        final prayers = await prayerRepo.getPrayersByDate(d);
        final isToday = i == 0;

        final map = <String, PrayerState>{};
        for (final p in prayers) {
          map[p.prayerName] = p.state;
        }

        final weekdayName = shortDays[d.weekday - 1];

        result.add(
          DayPrayerGridItem(
            date: d,
            dayNameAr: isToday ? 'اليوم' : weekdayName,
            dayNameShort: isToday ? 'Today' : weekdayName.substring(0, 3),
            isToday: isToday,
            prayers: map,
          ),
        );
      }

      return result;
    });

// Spiritual Journey Overview (matching screenshot 2 & 3)
class SpiritualJourneyOverview {
  final double todayPct;
  final double weekPct;
  final double monthPct;
  final double ninetyDaysPct;
  final int todayPrayersDone;
  final int todayQuranPages;
  final int todayQuranTarget;
  final int todayTasbihCount;

  const SpiritualJourneyOverview({
    required this.todayPct,
    required this.weekPct,
    required this.monthPct,
    required this.ninetyDaysPct,
    required this.todayPrayersDone,
    required this.todayQuranPages,
    required this.todayQuranTarget,
    required this.todayTasbihCount,
  });
}

/// Calculator configured with the user's Hijri offset and special days.
final commitmentCalculatorProvider = Provider<CommitmentCalculator>((ref) {
  return CommitmentCalculator(
    hijriOffset: ref.watch(hijriOffsetProvider),
    isSpecialFastingDay: ref.watch(specialFastingDayProvider),
  );
});

/// Counters that are remembrance of Allah; prayer counters such as
/// "الصف الأول" are not.
bool _isDhikrCounter(WorshipModel w) =>
    w.type == WorshipType.counter &&
    const ['azkar', 'dhikr', 'dua'].contains(w.category);

/// Taps on the electronic tasbih per day key (yyyy-MM-dd).
Future<Map<String, int>> _tasbihTotals(Ref ref) async =>
    (await ref.watch(azkarRepositoryProvider).loadTasbihState())?.dailyTotals ??
    const {};

final spiritualJourneyOverviewProvider =
    FutureProvider.autoDispose<SpiritualJourneyOverview>((ref) async {
      final worshipRepo = ref.watch(worshipRepositoryProvider);
      final prayerRepo = ref.watch(prayerRepositoryProvider);
      final quranRepo = ref.watch(quranRepositoryProvider);
      final calc = ref.watch(commitmentCalculatorProvider);
      final today = ref.watch(todayProvider);
      final settings = await ref.watch(appSettingsProvider.future);

      final worships = await worshipRepo.getAllWorships(
        includeInactive: false,
        includeRamadan: settings.isRamadanMode,
      );

      // One query per source for the longest window (90 days).
      final start90 = AppDateUtils.addDays(today, -89);
      final records = await worshipRepo.getRecordsByDateRange(start90, today);
      final prayers = await prayerRepo.getPrayerStatsByDateRange(
        start90,
        today,
      );
      final recordIndex = CommitmentCalculator.indexRecords(records);

      final prayersDoneByDay = <String, int>{};
      for (final p in prayers) {
        if (p.state == PrayerState.onTime || p.state == PrayerState.late_) {
          final k = AppDateUtils.dateToKey(p.date);
          prayersDoneByDay[k] = (prayersDoneByDay[k] ?? 0) + 1;
        }
      }
      final todayPrayersDone =
          prayersDoneByDay[AppDateUtils.dateToKey(today)] ?? 0;

      // Today Quran
      final todayQuran = await quranRepo.getProgressByDate(today);
      final todayQuranPages = todayQuran?.pagesRead ?? 0;

      // Today dhikr: dhikr counters logged today + the electronic tasbih
      final counterIds = {
        for (final w in worships)
          if (_isDhikrCounter(w)) w.id,
      };
      final tasbih = await _tasbihTotals(ref);
      int todayTasbih = tasbih[AppDateUtils.dateToKey(today)] ?? 0;
      for (final r in records) {
        if (AppDateUtils.isSameDay(r.date, today) &&
            counterIds.contains(r.worshipId)) {
          todayTasbih += r.currentValue;
        }
      }

      // Real percentages only: no data => 0 (#4).
      double pctForDays(int days) => calc.periodPercentage(
        worships: worships,
        days: AppDateUtils.daysInRange(
          AppDateUtils.addDays(today, -(days - 1)),
          today,
        ),
        recordIndex: recordIndex,
        prayersDoneByDay: prayersDoneByDay,
      );

      return SpiritualJourneyOverview(
        todayPct: pctForDays(1),
        weekPct: pctForDays(7),
        monthPct: pctForDays(30),
        ninetyDaysPct: pctForDays(90),
        todayPrayersDone: todayPrayersDone,
        todayQuranPages: todayQuranPages,
        todayQuranTarget: todayQuran?.dailyTarget ?? settings.dailyQuranTarget,
        todayTasbihCount: todayTasbih,
      );
    });

// Worship Statistics Result
class WorshipCommitmentItem {
  final WorshipModel worship;
  final int totalDaysRecorded;
  final int daysCompleted;
  final double commitmentPercentage;

  const WorshipCommitmentItem({
    required this.worship,
    required this.totalDaysRecorded,
    required this.daysCompleted,
    required this.commitmentPercentage,
  });
}

class OverallWorshipStats {
  final List<WorshipCommitmentItem> allCommitments;
  final List<WorshipCommitmentItem> topWorships;
  final List<WorshipCommitmentItem> needsImprovementWorships;
  final int totalDhikrCount;
  final int totalQuranPages;
  final double overallCommitmentRate;
  final int successfulDaysCount;

  const OverallWorshipStats({
    this.allCommitments = const [],
    required this.topWorships,
    required this.needsImprovementWorships,
    required this.totalDhikrCount,
    required this.totalQuranPages,
    required this.overallCommitmentRate,
    required this.successfulDaysCount,
  });
}

final overallWorshipStatsProvider =
    FutureProvider.autoDispose<OverallWorshipStats>((ref) async {
      final worshipRepo = ref.watch(worshipRepositoryProvider);
      final quranRepo = ref.watch(quranRepositoryProvider);
      final range = ref.watch(effectiveDateRangeProvider);
      final calc = ref.watch(commitmentCalculatorProvider);
      final settings = await ref.watch(appSettingsProvider.future);

      final worships = await worshipRepo.getAllWorships(
        includeInactive: false,
        includeRamadan: settings.isRamadanMode,
      );
      final records = await worshipRepo.getRecordsByDateRange(
        range.start,
        range.end,
      );
      final quranRecords = await quranRepo.getProgressByDateRange(
        range.start,
        range.end,
      );

      final days = AppDateUtils.daysInRange(range.start, range.end);
      final recordIndex = CommitmentCalculator.indexRecords(records);

      final List<WorshipCommitmentItem> commitmentList = [];
      final tasbih = await _tasbihTotals(ref);
      int totalDhikr = 0;
      for (final d in days) {
        totalDhikr += tasbih[AppDateUtils.dateToKey(d)] ?? 0;
      }
      int slotsDone = 0;
      int slotsApplicable = 0;

      for (final w in worships) {
        if (_isDhikrCounter(w)) {
          for (final r in records) {
            if (r.worshipId == w.id) totalDhikr += r.currentValue;
          }
        }
        final c = calc.forWorship(
          worship: w,
          days: days,
          recordIndex: recordIndex,
        );
        // Did not apply in this period (#22).
        if (c.applicableDays == 0) continue;
        slotsDone += c.completedDays;
        slotsApplicable += c.applicableDays;
        commitmentList.add(
          WorshipCommitmentItem(
            worship: w,
            totalDaysRecorded: c.applicableDays,
            daysCompleted: c.completedDays,
            commitmentPercentage: c.percentage,
          ),
        );
      }

      // Rankings only when there is real data (no fabricated lists, #4).
      final List<WorshipCommitmentItem> top5;
      final List<WorshipCommitmentItem> needsImprovement;
      if (slotsDone == 0) {
        top5 = const [];
        needsImprovement = const [];
      } else {
        final sorted = [...commitmentList]
          ..sort(
            (a, b) => b.commitmentPercentage.compareTo(a.commitmentPercentage),
          );
        top5 = sorted.where((i) => i.daysCompleted > 0).take(5).toList();
        final topIds = top5.map((i) => i.worship.id).toSet();
        needsImprovement = sorted.reversed
            .where(
              (i) =>
                  !topIds.contains(i.worship.id) &&
                  i.commitmentPercentage < 100,
            )
            .take(5)
            .toList();
      }

      int quranPages = 0;
      for (final q in quranRecords) {
        quranPages += q.pagesRead;
      }

      final overallRate = slotsApplicable == 0
          ? 0.0
          : (slotsDone / slotsApplicable * 100.0).clamp(0.0, 100.0);

      // Days with >= 70% of the applicable ACTIVE worships completed (#16).
      final successfulDays = calc.successfulDays(
        worships: worships,
        days: days,
        recordIndex: recordIndex,
      );

      final sortedAll = [...commitmentList]
        ..sort(
          (a, b) => b.commitmentPercentage.compareTo(a.commitmentPercentage),
        );

      return OverallWorshipStats(
        allCommitments: sortedAll,
        topWorships: top5,
        needsImprovementWorships: needsImprovement,
        totalDhikrCount: totalDhikr,
        totalQuranPages: quranPages,
        overallCommitmentRate: overallRate,
        successfulDaysCount: successfulDays,
      );
    });
