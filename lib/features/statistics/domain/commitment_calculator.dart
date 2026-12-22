import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';

/// Commitment of one worship over a period: completed / applicable days.
class WorshipCommitment {
  final int applicableDays;
  final int completedDays;

  const WorshipCommitment({
    required this.applicableDays,
    required this.completedDays,
  });

  /// 0..100, or 0 when the worship did not apply in the period.
  double get percentage => applicableDays == 0
      ? 0.0
      : (completedDays / applicableDays * 100.0).clamp(0.0, 100.0);
}

/// Pure statistics math (#4, #16, #22). No fabricated fallbacks: no data
/// means 0 / empty.
class CommitmentCalculator {
  final int hijriOffset;
  final bool Function(DateTime date)? isSpecialFastingDay;

  const CommitmentCalculator({this.hijriOffset = 0, this.isSpecialFastingDay});

  static String _key(DateTime d) => AppDateUtils.dateToKey(d);

  /// Index records by (worshipId, day) for O(1) lookups.
  static Map<String, DailyRecord> indexRecords(Iterable<DailyRecord> records) =>
      {for (final r in records) '${r.worshipId}|${_key(r.date)}': r};

  bool _applies(WorshipModel w, DateTime day, DailyRecord? rec) =>
      WorshipSchedule.appliesOn(
        w,
        day,
        hijriOffset: hijriOffset,
        isSpecialFastingDay: isSpecialFastingDay,
        hasMetRecord: WorshipGoal.isMet(w, rec),
      );

  WorshipCommitment forWorship({
    required WorshipModel worship,
    required List<DateTime> days,
    required Map<String, DailyRecord> recordIndex,
  }) {
    var applicable = 0;
    var completed = 0;
    for (final day in days) {
      final rec = recordIndex['${worship.id}|${_key(day)}'];
      if (!_applies(worship, day, rec)) continue;
      applicable++;
      if (WorshipGoal.isMet(worship, rec)) completed++;
    }
    return WorshipCommitment(
      applicableDays: applicable,
      completedDays: completed,
    );
  }

  /// (completed, applicable) worship-slots for one day, counting only the
  /// given (active) worships that apply that day.
  (int, int) dayTotals({
    required List<WorshipModel> worships,
    required DateTime day,
    required Map<String, DailyRecord> recordIndex,
  }) {
    var applicable = 0;
    var completed = 0;
    for (final w in worships) {
      final rec = recordIndex['${w.id}|${_key(day)}'];
      if (!_applies(w, day, rec)) continue;
      applicable++;
      if (WorshipGoal.isMet(w, rec)) completed++;
    }
    return (completed, applicable);
  }

  /// Days on which at least [threshold] of the applicable active worships
  /// were completed. Records of inactive/deleted worships are ignored.
  int successfulDays({
    required List<WorshipModel> worships,
    required List<DateTime> days,
    required Map<String, DailyRecord> recordIndex,
    double threshold = 0.7,
  }) {
    var count = 0;
    for (final day in days) {
      final (done, total) = dayTotals(
        worships: worships,
        day: day,
        recordIndex: recordIndex,
      );
      if (total > 0 && done / total >= threshold) count++;
    }
    return count;
  }

  /// Overall percentage over [days] combining worship slots and the five
  /// daily prayers ([prayersDoneByDay] = prayers prayed per day key).
  double periodPercentage({
    required List<WorshipModel> worships,
    required List<DateTime> days,
    required Map<String, DailyRecord> recordIndex,
    Map<String, int> prayersDoneByDay = const {},
    int prayersPerDay = 5,
  }) {
    var done = 0;
    var total = 0;
    for (final day in days) {
      final (d, t) = dayTotals(
        worships: worships,
        day: day,
        recordIndex: recordIndex,
      );
      done += d + (prayersDoneByDay[_key(day)] ?? 0).clamp(0, prayersPerDay);
      total += t + prayersPerDay;
    }
    if (total == 0) return 0.0;
    return (done / total * 100.0).clamp(0.0, 100.0);
  }
}
