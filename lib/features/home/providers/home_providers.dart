import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/services/settings_update_queue.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/prayer_status.dart';
import 'package:islamic_daily_tracker/data/models/quran_progress.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/statistics/domain/commitment_calculator.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';
import 'package:uuid/uuid.dart';

// Selected Date State
final selectedDateProvider = StateProvider<DateTime>((ref) {
  return AppDateUtils.getDateOnly(DateTime.now());
});

/// Today's calendar date. Refreshed by MainShell on resume and at midnight so
/// date-dependent providers (stats ranges, streaks) never go stale (#20).
final todayProvider = StateProvider<DateTime>((ref) {
  return AppDateUtils.getDateOnly(DateTime.now());
});

// App Settings Provider
final appSettingsProvider = FutureProvider<AppSettings>((ref) async {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.getSettings();
});

/// User's Hijri day adjustment (-2..2) used by every Hijri computation (#23).
final hijriOffsetProvider = Provider<int>((ref) {
  return ref.watch(appSettingsProvider).value?.hijriAdjustment ?? 0;
});

/// Special fasting occasions (Ashura, Arafah, ...) honouring the Hijri offset.
final specialFastingDayProvider = Provider<bool Function(DateTime)>((ref) {
  final offset = ref.watch(hijriOffsetProvider);
  return (date) =>
      NotificationService.getSpecialFastingOccasion(
        AppDateUtils.addDays(date, offset),
      ) !=
      null;
});

// Prayers for Selected Date
final dailyPrayersProvider = FutureProvider.autoDispose<List<PrayerStatus>>((
  ref,
) async {
  final date = ref.watch(selectedDateProvider);
  final repo = ref.watch(prayerRepositoryProvider);
  final existing = await repo.getPrayersByDate(date);

  // Return standard 5 prayers, matching recorded or returning notRecorded
  return AppConstants.prayerNames.map((name) {
    return existing.firstWhere(
      (p) => p.prayerName == name,
      orElse: () => PrayerStatus(
        id: '',
        prayerName: name,
        state: PrayerState.notRecorded,
        date: date,
      ),
    );
  }).toList();
});

// Active Worships (including Ramadan if Ramadan mode enabled)
final activeWorshipsProvider = FutureProvider.autoDispose<List<WorshipModel>>((
  ref,
) async {
  final repo = ref.watch(worshipRepositoryProvider);
  final settings = await ref.watch(appSettingsProvider.future);
  return repo.getAllWorships(
    includeInactive: false,
    includeRamadan: settings.isRamadanMode,
  );
});

// Daily Records for Selected Date
final dailyRecordsProvider = FutureProvider.autoDispose<List<DailyRecord>>((
  ref,
) async {
  final date = ref.watch(selectedDateProvider);
  final repo = ref.watch(worshipRepositoryProvider);
  return repo.getRecordsByDate(date);
});

class HijriMonthlyWorshipStat {
  final int completedDays;
  final int sumValue;

  /// Days of this Hijri month on which the worship's rule applies (#22).
  /// Deliberately ignores created_at, so the monthly target stays the same
  /// when the user logs days before the worship was added.
  final int applicableDays;

  const HijriMonthlyWorshipStat({
    required this.completedDays,
    required this.sumValue,
    required this.applicableDays,
  });
}

class HijriMonthlySummary {
  final String monthName;
  final int daysInMonth;
  final Map<String, HijriMonthlyWorshipStat> byWorship;

  const HijriMonthlySummary({
    required this.monthName,
    required this.daysInMonth,
    required this.byWorship,
  });
}

// Hijri Monthly Stats Provider (calculated from 1st of current Hijri month)
final hijriMonthlyStatsProvider =
    FutureProvider.autoDispose<HijriMonthlySummary>((ref) async {
      final selectedDate = ref.watch(selectedDateProvider);
      final offset = ref.watch(hijriOffsetProvider);
      final isSpecial = ref.watch(specialFastingDayProvider);
      // Depend on dailyRecordsProvider so monthly stats refresh on any toggle/increment
      ref.watch(dailyRecordsProvider);
      final worships = await ref.watch(activeWorshipsProvider.future);

      final hijri = AppDateUtils.hijriOf(selectedDate, offsetDays: offset);
      final daysInMonth = hijri.lengthOfMonth;
      final monthStart = AppDateUtils.addDays(selectedDate, -(hijri.hDay - 1));
      final monthEnd = AppDateUtils.addDays(monthStart, daysInMonth - 1);
      final monthName = AppDateUtils.hijriMonthName(hijri);

      final repo = ref.watch(worshipRepositoryProvider);
      final records = await repo.getRecordsByDateRange(monthStart, monthEnd);
      final index = CommitmentCalculator.indexRecords(records);
      final days = AppDateUtils.daysInRange(monthStart, monthEnd);
      final calc = CommitmentCalculator(
        hijriOffset: offset,
        isSpecialFastingDay: isSpecial,
      );

      final byWorship = <String, HijriMonthlyWorshipStat>{};
      for (final w in worships) {
        final c = calc.forWorship(worship: w, days: days, recordIndex: index);
        var sum = 0;
        for (final r in records) {
          if (r.worshipId == w.id) sum += r.currentValue;
        }
        byWorship[w.id] = HijriMonthlyWorshipStat(
          completedDays: c.completedDays,
          sumValue: sum,
          // Special fasts may be logged outside their fixed days (e.g. the
          // six of Shawwal later in the month), so never show "7 / 6".
          applicableDays: math.max(
            c.completedDays,
            days
                .where(
                  (d) => WorshipSchedule.ruleApplies(
                    w,
                    d,
                    hijriOffset: offset,
                    isSpecialFastingDay: isSpecial,
                  ),
                )
                .length,
          ),
        );
      }

      return HijriMonthlySummary(
        monthName: monthName,
        daysInMonth: daysInMonth,
        byWorship: byWorship,
      );
    });

// Daily Completion Progress Calculator
class DailyProgressSummary {
  final int totalCount;
  final int completedCount;
  final double percentage;

  const DailyProgressSummary({
    required this.totalCount,
    required this.completedCount,
    required this.percentage,
  });
}

final dailyProgressProvider = Provider.autoDispose<DailyProgressSummary>((ref) {
  final worships = ref.watch(activeWorshipsProvider).value ?? [];
  final records = ref.watch(dailyRecordsProvider).value ?? [];
  final date = ref.watch(selectedDateProvider);
  final calc = CommitmentCalculator(
    hijriOffset: ref.watch(hijriOffsetProvider),
    isSpecialFastingDay: ref.watch(specialFastingDayProvider),
    // The list shows every worship on any day, so count them all: otherwise
    // the total grows with each tick on days before they were added.
    ignoreCreatedAt: true,
  );

  final (completed, total) = calc.dayTotals(
    worships: worships,
    day: date,
    recordIndex: CommitmentCalculator.indexRecords(records),
  );
  if (total == 0) {
    return const DailyProgressSummary(
      totalCount: 0,
      completedCount: 0,
      percentage: 0.0,
    );
  }
  final double pct = (completed / total) * 100.0;
  return DailyProgressSummary(
    totalCount: total,
    completedCount: completed,
    percentage: pct.clamp(0.0, 100.0),
  );
});

// Consecutive Days Streak Provider
final consecutiveDaysStreakProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  final prayerRepo = ref.watch(prayerRepositoryProvider);
  final today = ref.watch(todayProvider);
  ref.watch(dailyPrayersProvider); // refresh when prayers change

  final start = AppDateUtils.addDays(today, -364);
  final all = await prayerRepo.getPrayerStatsByDateRange(start, today);
  final prayedDays = <String>{
    for (final p in all)
      if (p.state == PrayerState.onTime || p.state == PrayerState.late_)
        AppDateUtils.dateToKey(p.date),
  };

  int streak = 0;
  for (int i = 0; i < 365; i++) {
    final d = AppDateUtils.addDays(today, -i);
    if (prayedDays.contains(AppDateUtils.dateToKey(d))) {
      streak++;
    } else {
      if (i == 0) continue; // today not logged yet: don't break the streak
      break;
    }
  }
  return streak;
});

// Action Handlers
class HomeActions {
  final Ref _ref;
  final _uuid = const Uuid();

  HomeActions(this._ref);

  /// Logging is only allowed for today and past days (#12).
  bool _isWritable(DateTime date) => !AppDateUtils.isFuture(date);

  /// Sets the status of one of the five prayers for the selected date.
  /// [PrayerState.notRecorded] clears the log.
  Future<void> setPrayerStatus(PrayerStatus current, PrayerState state) async {
    final repo = _ref.read(prayerRepositoryProvider);
    final date = _ref.read(selectedDateProvider);
    if (!_isWritable(date)) return;
    if (current.state == state && current.id.isNotEmpty) return;

    final newStatus = current.copyWith(
      id: current.id.isEmpty ? _uuid.v4() : current.id,
      state: state,
      date: date,
    );

    await repo.savePrayerStatus(newStatus);
    _ref.invalidate(dailyPrayersProvider);
  }

  /// Worship writes run one at a time and always start from the stored
  /// record, so quick repeated taps never compute from a stale value.
  /// (Per instance: homeActionsProvider is a single app-wide instance; a
  /// static chain would also leak across ProviderContainers/test zones.)
  Future<void> _writeChain = Future.value();

  Future<void> _serialWrite(Future<void> Function() body) {
    final next = _writeChain.then((_) => body());
    _writeChain = next.catchError((_) {});
    return next;
  }

  Future<DailyRecord?> _freshRecord(String worshipId, DateTime date) async {
    final records = await _ref
        .read(worshipRepositoryProvider)
        .getRecordsByDate(date);
    for (final r in records) {
      if (r.worshipId == worshipId) return r;
    }
    return null;
  }

  Future<void> toggleBooleanWorship(
    WorshipModel worship,
    DailyRecord? staleRecord,
  ) => _serialWrite(() async {
    final repo = _ref.read(worshipRepositoryProvider);
    final date = _ref.read(selectedDateProvider);
    if (!_isWritable(date)) return;
    final currentRecord = await _freshRecord(worship.id, date);
    final isDone = !(currentRecord?.isCompleted ?? false);

    final record =
        (currentRecord ??
                DailyRecord(
                  id: _uuid.v4(),
                  worshipId: worship.id,
                  date: date,
                  targetValue: 1,
                ))
            .copyWith(
              isCompleted: isDone,
              currentValue: isDone ? 1 : 0,
              targetValue: 1,
            );

    await repo.saveRecord(record);
    _ref.invalidate(dailyRecordsProvider);
  });

  /// One tap = [delta] of +/-1; long-press passes a bigger step. The value
  /// never jumps over the target (see [CounterStep]).
  Future<void> incrementCounterWorship(
    WorshipModel worship,
    DailyRecord? staleRecord, {
    int delta = 1,
  }) => _serialWrite(() async {
    final repo = _ref.read(worshipRepositoryProvider);
    final date = _ref.read(selectedDateProvider);
    if (!_isWritable(date)) return;
    final currentRecord = await _freshRecord(worship.id, date);
    final target = WorshipGoal.targetFor(worship);
    final currentVal = currentRecord?.currentValue ?? 0;
    final newVal = CounterStep.next(
      current: currentVal,
      target: target,
      delta: delta,
    );
    if (newVal == currentVal && currentRecord != null) return;

    final record =
        (currentRecord ??
                DailyRecord(
                  id: _uuid.v4(),
                  worshipId: worship.id,
                  date: date,
                  targetValue: target,
                ))
            .copyWith(
              currentValue: newVal,
              targetValue: target,
              isCompleted: newVal >= target,
            );

    await repo.saveRecord(record);
    _ref.invalidate(dailyRecordsProvider);
  });

  Future<void> updateQuantityWorship(
    WorshipModel worship,
    DailyRecord? currentRecord,
    int value,
  ) async {
    final repo = _ref.read(worshipRepositoryProvider);
    final date = _ref.read(selectedDateProvider);
    if (!_isWritable(date) || value < 0) return;
    final target = WorshipGoal.targetFor(worship);

    final record =
        (currentRecord ??
                DailyRecord(
                  id: _uuid.v4(),
                  worshipId: worship.id,
                  date: date,
                  targetValue: target,
                ))
            .copyWith(
              currentValue: value,
              targetValue: target,
              isCompleted: value >= target,
            );

    await repo.saveRecord(record);
    await _syncQuranLog(worship, date, value, target);
    _ref.invalidate(dailyRecordsProvider);
  }

  /// Mirrors the home "ورد القرآن" value into the Quran log, which feeds the
  /// Quran tab, its history and the statistics (the other direction is done
  /// by QuranActions.logReading).
  Future<void> _syncQuranLog(
    WorshipModel worship,
    DateTime date,
    int quarters,
    int target,
  ) async {
    if (worship.type != WorshipType.quantity) return;
    final quran = _ref.read(quranRepositoryProvider);
    final wird = await quran.getQuranWirdWorship();
    if (wird?.id != worship.id) return;
    final existing = await quran.getProgressByDate(date);
    if (existing == null && quarters == 0) return;
    await quran.saveProgress(
      (existing ?? QuranProgress(id: _uuid.v4(), date: date)).copyWith(
        pagesRead: quarters,
        dailyTarget: target,
      ),
    );
  }

  Future<void> updatePrayerNotification(
    String prayerName, {
    required bool enabled,
  }) async {
    if (enabled) {
      await NotificationService().requestPermissions();
    }
    final updated = await SettingsUpdateQueue.update(
      _ref.read(settingsRepositoryProvider),
      (current) => current.copyWith(
        prayerNotifEnabled: {
          ...current.prayerNotifEnabled,
          prayerName: enabled,
        },
      ),
    );
    _ref.invalidate(appSettingsProvider);
    await NotificationService().syncAllNotifications(updated);
  }

  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    required String locationName,
    bool? autoLocationEnabled,
    String? calculationMethod,
  }) async {
    final updated = await SettingsUpdateQueue.update(
      _ref.read(settingsRepositoryProvider),
      (current) => current.copyWith(
        latitude: latitude,
        longitude: longitude,
        locationName: locationName,
        autoLocationEnabled: autoLocationEnabled,
        calculationMethod: calculationMethod,
      ),
    );
    _ref.invalidate(appSettingsProvider);
    await NotificationService().syncAllNotifications(updated);
  }

  /// Detects the GPS location and saves it.
  ///
  /// [enableAuto] (defaults to [requestPermission], i.e. true for the
  /// user-tapped GPS buttons) switches the app to automatic location. When
  /// false (e.g. right after the permissions dialog) a manually chosen city
  /// is respected: coordinates update only if auto-location is already on,
  /// otherwise notifications are just re-synced. Returns true if the saved
  /// location changed.
  Future<bool> refreshAutoLocation({
    bool requestPermission = true,
    bool? enableAuto,
  }) async {
    final repo = _ref.read(settingsRepositoryProvider);
    final forceAuto = enableAuto ?? requestPermission;
    if (!forceAuto) {
      final current = await repo.getSettings();
      if (!current.autoLocationEnabled) {
        await NotificationService().syncAllNotifications(current);
        return false;
      }
    }
    final detected = await PrayerTimeService.detectLocation(
      requestPermissionIfNeeded: requestPermission,
    );
    if (detected == null) return false;
    await updateLocation(
      latitude: detected.lat,
      longitude: detected.lng,
      locationName: detected.name,
      autoLocationEnabled: forceAuto ? true : null,
    );
    return true;
  }

  Future<void> updateFastingNotifications({
    bool? monThu,
    bool? whiteDays,
    bool? specialDays,
    String? time,
  }) async {
    if (monThu == true || whiteDays == true || specialDays == true) {
      await NotificationService().requestPermissions();
    }
    final updated = await SettingsUpdateQueue.update(
      _ref.read(settingsRepositoryProvider),
      (current) => current.copyWith(
        fastingMonThuNotifEnabled: monThu,
        fastingWhiteDaysNotifEnabled: whiteDays,
        fastingSpecialDaysNotifEnabled: specialDays,
        fastingNotifTime: time,
      ),
    );
    _ref.invalidate(appSettingsProvider);
    await NotificationService().syncAllNotifications(updated);
  }

  Future<void> updateAdhanSettings({
    bool? adhanEnabled,
    String? selectedAdhanKey,
    String? customAdhanPath,
    String? customAdhanName,
    String? customIqamaPath,
    String? customIqamaName,
  }) async {
    final updated = await SettingsUpdateQueue.update(
      _ref.read(settingsRepositoryProvider),
      (current) => current.copyWith(
        adhanEnabled: adhanEnabled,
        selectedAdhanKey: selectedAdhanKey,
        customAdhanPath: customAdhanPath,
        customAdhanName: customAdhanName,
        customIqamaPath: customIqamaPath,
        customIqamaName: customIqamaName,
      ),
    );
    _ref.invalidate(appSettingsProvider);
    await NotificationService().syncAllNotifications(updated);
  }
}

final homeActionsProvider = Provider<HomeActions>((ref) {
  return HomeActions(ref);
});
