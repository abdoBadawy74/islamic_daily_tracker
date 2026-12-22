import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/services/prayer_alarm_schedule.dart';

const prayers = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
const allOn = {
  'الفجر': true,
  'الظهر': true,
  'العصر': true,
  'المغرب': true,
  'العشاء': true,
};

/// Times that drift one minute per day, like real prayer times.
Map<String, DateTime> driftingTimes(DateTime date) {
  final drift = date.difference(DateTime(2026, 1, 1)).inDays % 30;
  DateTime at(int h, int m) =>
      DateTime(date.year, date.month, date.day, h, m + drift);
  return {
    'الفجر': at(4, 30),
    'الظهر': at(12, 0),
    'العصر': at(15, 20),
    'المغرب': at(18, 0),
    'العشاء': at(19, 30),
  };
}

void main() {
  test('builds one-shot alerts for N days with the daily drift (no repeat)', () {
    // Mar 2 = day 60 → drift 0..6 over the week (no %30 wrap).
    final now = DateTime(2026, 3, 2, 0, 0);
    final alerts = PrayerAlarmSchedule.build(
      now: now,
      days: 7,
      prayerNames: prayers,
      enabled: allOn,
      timesFor: driftingTimes,
    );
    expect(alerts.length, 7 * 5 * 3);
    final fajrAdhans = alerts
        .where((a) => a.prayerName == 'الفجر' && a.kind == PrayerAlertKind.adhan)
        .toList();
    expect(fajrAdhans.length, 7);
    // Each day's Fajr is computed for that day (minute shifts by one).
    for (int i = 1; i < fajrAdhans.length; i++) {
      final prev = fajrAdhans[i - 1].time;
      final cur = fajrAdhans[i].time;
      expect(cur.day != prev.day, isTrue);
      expect(cur.minute, (prev.minute + 1) % 60);
    }
    // Sorted chronologically.
    for (int i = 1; i < alerts.length; i++) {
      expect(alerts[i].time.isBefore(alerts[i - 1].time), isFalse);
    }
  });

  test('never includes past alerts', () {
    final now = DateTime(2026, 3, 1, 13, 0);
    final alerts = PrayerAlarmSchedule.build(
      now: now,
      days: 2,
      prayerNames: prayers,
      enabled: allOn,
      timesFor: driftingTimes,
    );
    expect(alerts.every((a) => a.time.isAfter(now)), isTrue);
    // Today: Fajr (pre/adhan/iqama) and Dhuhr pre/adhan/iqama (11:45..12:15) are gone.
    final today = alerts.where((a) => a.dayOffset == 0).toList();
    expect(today.any((a) => a.prayerName == 'الفجر'), isFalse);
    expect(today.any((a) => a.prayerName == 'الظهر'), isFalse);
    expect(today.where((a) => a.prayerName == 'العصر').length, 3);
  });

  test('respects disabled prayers and alert kinds', () {
    final alerts = PrayerAlarmSchedule.build(
      now: DateTime(2026, 3, 1),
      days: 3,
      prayerNames: prayers,
      enabled: {...allOn, 'العصر': false},
      timesFor: driftingTimes,
      kinds: const {PrayerAlertKind.adhan},
    );
    expect(alerts.length, 3 * 4);
    expect(alerts.any((a) => a.prayerName == 'العصر'), isFalse);
  });

  for (final dst in [
    DateTime(2026, 3, 8), // US spring forward
    DateTime(2026, 4, 24), // Egypt DST start (last Friday of April)
    DateTime(2026, 10, 25), // EU fall back
    DateTime(2026, 10, 29), // Egypt DST end (last Thursday of October)
  ]) {
    test('DST day ${dst.month}/${dst.day}: every calendar day exactly once', () {
      final now = DateTime(dst.year, dst.month, dst.day - 3);
      final alerts = PrayerAlarmSchedule.build(
        now: now,
        days: 7,
        prayerNames: prayers,
        enabled: allOn,
        timesFor: driftingTimes,
        kinds: const {PrayerAlertKind.adhan},
      );
      final dhuhrDays = alerts
          .where((a) => a.prayerName == 'الظهر')
          .map((a) => DateTime(a.time.year, a.time.month, a.time.day))
          .toList();
      final expectedDays = [
        for (int i = 0; i < 7; i++) DateTime(now.year, now.month, now.day + i)
      ];
      expect(dhuhrDays, expectedDays);
      // Wall-clock hour is preserved across the transition.
      expect(alerts.where((a) => a.prayerName == 'الظهر').every((a) => a.time.hour == 12),
          isTrue);
    });
  }

  test('IDs are unique and stay inside their documented ranges', () {
    final alerts = PrayerAlarmSchedule.build(
      now: DateTime(2026, 3, 1),
      days: PrayerAlarmSchedule.maxDays,
      prayerNames: prayers,
      enabled: allOn,
      timesFor: driftingTimes,
    );
    final nativeIds =
        alerts.map((a) => a.idFrom(PrayerAlarmSchedule.nativeIdBase)).toList();
    final pluginIds =
        alerts.map((a) => a.idFrom(PrayerAlarmSchedule.pluginIdBase)).toList();
    expect(nativeIds.toSet().length, alerts.length);
    expect(pluginIds.toSet().length, alerts.length);
    expect(
        nativeIds.every((id) =>
            id >= PrayerAlarmSchedule.nativeIdBase &&
            id <= PrayerAlarmSchedule.nativeIdMax),
        isTrue);
    expect(pluginIds.every(PrayerAlarmSchedule.isPluginPrayerId), isTrue);
    // Never collides with fasting (200-239), test (999) or FG service (777).
    for (final id in [...nativeIds, ...pluginIds]) {
      expect(id >= 200 && id < 240, isFalse);
      expect(id == 999 || id == 777, isFalse);
    }
  });

  test('days are clamped to maxDays', () {
    final alerts = PrayerAlarmSchedule.build(
      now: DateTime(2026, 3, 1),
      days: 100,
      prayerNames: prayers,
      enabled: allOn,
      timesFor: driftingTimes,
      kinds: const {PrayerAlertKind.adhan},
    );
    expect(alerts.length, PrayerAlarmSchedule.maxDays * 5);
  });

  group('iOS 64 pending-notification budget', () {
    test('budget accounts for other pending notifications', () {
      expect(PrayerAlarmSchedule.iosPrayerBudget(9), 64 - 9 - 2);
      expect(PrayerAlarmSchedule.iosPrayerBudget(100), 0);
    });

    test('10 days × 5 prayers × 3 kinds is trimmed below 64, adhan first', () {
      final alerts = PrayerAlarmSchedule.build(
        now: DateTime(2026, 3, 1),
        days: 10,
        prayerNames: prayers,
        enabled: allOn,
        timesFor: driftingTimes,
      );
      expect(alerts.length, 150);
      // Worst-case fasting on iOS: 2 weekly + 3 white days + 4 special days.
      final budget = PrayerAlarmSchedule.iosPrayerBudget(2 + 3 + 4);
      final picked = PrayerAlarmSchedule.limitToBudget(alerts, budget);
      expect(picked.length, budget);
      expect(picked.length + 9, lessThan(64));
      // All 50 adhan alerts (10 days) are kept before any pre/iqama alert.
      expect(picked.where((a) => a.kind == PrayerAlertKind.adhan).length, 50);
      final others = picked.where((a) => a.kind != PrayerAlertKind.adhan);
      // The extra slots go to the soonest pre/iqama alerts.
      expect(others.every((a) => a.dayOffset == 0), isTrue);
      for (int i = 1; i < picked.length; i++) {
        expect(picked[i].time.isBefore(picked[i - 1].time), isFalse);
      }
    });

    test('small budgets and no-op cases', () {
      final alerts = PrayerAlarmSchedule.build(
        now: DateTime(2026, 3, 1),
        days: 1,
        prayerNames: prayers,
        enabled: allOn,
        timesFor: driftingTimes,
      );
      expect(PrayerAlarmSchedule.limitToBudget(alerts, 0), isEmpty);
      expect(PrayerAlarmSchedule.limitToBudget(alerts, 100).length, 15);
      final three = PrayerAlarmSchedule.limitToBudget(alerts, 3);
      expect(three.every((a) => a.kind == PrayerAlertKind.adhan), isTrue);
    });
  });
}
