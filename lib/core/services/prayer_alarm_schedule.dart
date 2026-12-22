/// Pure, platform-independent generation of one-shot prayer alerts for the
/// next N days. Every alert is an absolute instant, so nothing repeats at a
/// fixed clock time (prayer times shift 1–2 minutes a day).
///
/// Notification / alarm ID ranges used by the app (must never overlap):
///   100–104, 300–304, 400–404  legacy repeating plugin notifications
///                              (no longer scheduled; cancelled on sync)
///   200–239                    fasting reminders (plugin)
///   500–504, 600–604, 700–704  legacy native AlarmManager request codes
///                              (no longer scheduled; cancelled natively)
///   777                        native adhan foreground-service notification
///   999                        test notification (plugin)
///   1000–2999                  plugin one-shot prayer alerts (iOS / fallback):
///                              [pluginIdBase] + day*100 + kind*10 + prayer
///   10000–12999                native AlarmManager prayer alarms (Android):
///                              [nativeIdBase] + day*100 + kind*10 + prayer
///   30000–30099                native post-alert notifications
///                              (30000 + kind*10 + prayer, see Kotlin side)
///   ~1.7e9 (epoch seconds)     FCM foreground notifications
library;

enum PrayerAlertKind { adhan, prePrayer, iqama }

extension PrayerAlertKindX on PrayerAlertKind {
  /// Mode string understood by the native AdhanForegroundService.
  String get nativeMode {
    switch (this) {
      case PrayerAlertKind.adhan:
        return 'adhan';
      case PrayerAlertKind.prePrayer:
        return 'pre_prayer';
      case PrayerAlertKind.iqama:
        return 'iqama';
    }
  }
}

class PrayerAlert {
  final int dayOffset;
  final int prayerIndex;
  final String prayerName;
  final PrayerAlertKind kind;
  final DateTime time;

  const PrayerAlert({
    required this.dayOffset,
    required this.prayerIndex,
    required this.prayerName,
    required this.kind,
    required this.time,
  });

  int idFrom(int base) =>
      base + dayOffset * 100 + kind.index * 10 + prayerIndex;

  @override
  String toString() =>
      'PrayerAlert($prayerName ${kind.name} d$dayOffset $time)';
}

class PrayerAlarmSchedule {
  PrayerAlarmSchedule._();

  static const int pluginIdBase = 1000;
  static const int pluginIdMax = 2999;
  static const int nativeIdBase = 10000;
  static const int nativeIdMax = 12999;

  /// Max days representable by the ID scheme (day*100 must stay < 2000).
  static const int maxDays = 20;

  /// iOS keeps only the 64 soonest pending local notifications.
  static const int iosPendingLimit = 64;

  static const Duration preOffset = Duration(minutes: 15);
  static const Duration iqamaOffset = Duration(minutes: 15);

  /// Builds alerts for today plus the following `days - 1` calendar days.
  ///
  /// Days are advanced with `DateTime(y, m, d + i)` so DST transitions never
  /// skip or repeat a day. Alerts at or before [now] are dropped. Result is
  /// sorted chronologically.
  static List<PrayerAlert> build({
    required DateTime now,
    required int days,
    required List<String> prayerNames,
    required Map<String, bool> enabled,
    required Map<String, DateTime> Function(DateTime date) timesFor,
    Set<PrayerAlertKind> kinds = const {
      PrayerAlertKind.adhan,
      PrayerAlertKind.prePrayer,
      PrayerAlertKind.iqama,
    },
  }) {
    final dayCount = days.clamp(1, maxDays);
    final alerts = <PrayerAlert>[];
    for (int d = 0; d < dayCount; d++) {
      final date = DateTime(now.year, now.month, now.day + d);
      final times = timesFor(date);
      for (int i = 0; i < prayerNames.length; i++) {
        final name = prayerNames[i];
        if (!(enabled[name] ?? true)) continue;
        final t = times[name];
        if (t == null) continue;
        for (final kind in kinds) {
          final at = switch (kind) {
            PrayerAlertKind.adhan => t,
            PrayerAlertKind.prePrayer => t.subtract(preOffset),
            PrayerAlertKind.iqama => t.add(iqamaOffset),
          };
          if (!at.isAfter(now)) continue;
          alerts.add(
            PrayerAlert(
              dayOffset: d,
              prayerIndex: i,
              prayerName: name,
              kind: kind,
              time: at,
            ),
          );
        }
      }
    }
    alerts.sort((a, b) => a.time.compareTo(b.time));
    return alerts;
  }

  /// Keeps at most [maxCount] alerts: adhan alerts first (chronologically),
  /// then pre-prayer / iqama alerts for the nearest times. Result is sorted
  /// chronologically.
  static List<PrayerAlert> limitToBudget(
    List<PrayerAlert> alerts,
    int maxCount,
  ) {
    if (maxCount <= 0) return const [];
    if (alerts.length <= maxCount) return List.of(alerts);
    final adhan = alerts.where((a) => a.kind == PrayerAlertKind.adhan).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    final others = alerts.where((a) => a.kind != PrayerAlertKind.adhan).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    final picked = <PrayerAlert>[...adhan.take(maxCount)];
    final remaining = maxCount - picked.length;
    if (remaining > 0) picked.addAll(others.take(remaining));
    picked.sort((a, b) => a.time.compareTo(b.time));
    return picked;
  }

  /// Number of prayer notifications that may be pending on iOS once
  /// [otherPending] (fasting reminders etc.) are counted, keeping [reserve]
  /// free slots.
  static int iosPrayerBudget(int otherPending, {int reserve = 2}) {
    final b = iosPendingLimit - otherPending - reserve;
    return b < 0 ? 0 : b;
  }

  static bool isPluginPrayerId(int id) =>
      (id >= pluginIdBase && id <= pluginIdMax) ||
      (id >= 100 && id <= 104) ||
      (id >= 300 && id <= 304) ||
      (id >= 400 && id <= 404);
}
