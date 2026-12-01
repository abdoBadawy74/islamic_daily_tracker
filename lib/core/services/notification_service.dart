import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _prayerChannelId = 'prayer_reminders';
  static const String _prayerChannelName = 'تنبيهات الصلوات';
  static const String _prayerChannelDesc = 'تنبيهات أوقات الصلوات الخمس اليومية';

  static const String _fastingChannelId = 'fasting_reminders';
  static const String _fastingChannelName = 'تنبيهات الصيام';
  static const String _fastingChannelDesc =
      'تذكير بصيام الاثنين والخميس والأيام القمرية والأيام الخاصة';

  Future<void> init() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    _configureLocalTimeZone();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }

  void _configureLocalTimeZone() {
    final nowOffset = DateTime.now().timeZoneOffset;
    for (final location in tz.timeZoneDatabase.locations.values) {
      if (location.currentTimeZone.offset == nowOffset) {
        tz.setLocalLocation(location);
        return;
      }
    }
  }

  Future<bool> requestPermissions() async {
    await init();
    bool granted = true;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final notifGranted = await androidImpl?.requestNotificationsPermission();
      granted = notifGranted ?? true;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final notifGranted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      granted = notifGranted ?? true;
    }

    return granted;
  }

  NotificationDetails _prayerNotificationDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _prayerChannelId,
        _prayerChannelName,
        channelDescription: _prayerChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
  }

  NotificationDetails _fastingNotificationDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _fastingChannelId,
        _fastingChannelName,
        channelDescription: _fastingChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
  }

  Future<void> syncAllNotifications(AppSettings settings) async {
    await init();
    await _syncPrayerNotifications(settings);
    await _syncFastingNotifications(settings);
  }

  Future<void> _syncPrayerNotifications(AppSettings settings) async {
    final calculatedTimes = PrayerTimeService.getPrayerTimes(
      settings.latitude,
      settings.longitude,
    );

    for (int i = 0; i < AppConstants.prayerNames.length; i++) {
      final prayer = AppConstants.prayerNames[i];
      final id = 100 + i;
      final enabled = settings.prayerNotifEnabled[prayer] ?? true;

      await _plugin.cancel(id: id);
      if (!enabled) continue;

      final dt = calculatedTimes[prayer]!;
      final scheduled = _nextInstanceOfTime(dt.hour, dt.minute);

      await _plugin.zonedSchedule(
        id: id,
        title: 'حان وقت صلاة $prayer',
        body: 'حيّ على الصلاة، حيّ على الفلاح • لا تنسَ تسجيل صلاتك',
        scheduledDate: scheduled,
        notificationDetails: _prayerNotificationDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  Future<void> _syncFastingNotifications(AppSettings settings) async {
    final time = _parseTime(settings.fastingNotifTime);
    final hour = time.$1;
    final minute = time.$2;

    // 1. Monday & Thursday (IDs 200, 201) - remind on Sunday & Wednesday evening
    await _plugin.cancel(id: 200);
    await _plugin.cancel(id: 201);
    if (settings.fastingMonThuNotifEnabled) {
      await _plugin.zonedSchedule(
        id: 200,
        title: 'تذكير بصيام الاثنين غداً',
        body: 'تُعرض الأعمال يومي الاثنين والخميس، جدّد نيتك وتهيّأ للسحور',
        scheduledDate: _nextInstanceOfWeekday(DateTime.sunday, hour, minute),
        notificationDetails: _fastingNotificationDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
      await _plugin.zonedSchedule(
        id: 201,
        title: 'تذكير بصيام الخميس غداً',
        body: 'تُعرض الأعمال يومي الاثنين والخميس، جدّد نيتك وتهيّأ للسحور',
        scheduledDate: _nextInstanceOfWeekday(DateTime.wednesday, hour, minute),
        notificationDetails: _fastingNotificationDetails(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }

    // 2. White Days / الأيام القمرية (IDs 210..219)
    for (int id = 210; id < 220; id++) {
      await _plugin.cancel(id: id);
    }
    if (settings.fastingWhiteDaysNotifEnabled) {
      final now = tz.TZDateTime.now(tz.local);
      int slot = 210;
      for (int offset = 0; offset < 45 && slot < 220; offset++) {
        final remindDay = DateTime(now.year, now.month, now.day).add(Duration(days: offset));
        final remindDateTime = tz.TZDateTime(
          tz.local,
          remindDay.year,
          remindDay.month,
          remindDay.day,
          hour,
          minute,
        );
        if (!remindDateTime.isAfter(now)) continue;

        final tomorrow = remindDay.add(const Duration(days: 1));
        final hijri = HijriCalendar.fromDate(tomorrow);
        if (hijri.hMonth != 9 &&
            (hijri.hDay == 13 || hijri.hDay == 14 || hijri.hDay == 15)) {
          final monthName = AppDateUtils.hijriMonthNames[hijri.hMonth - 1];
          await _plugin.zonedSchedule(
            id: slot++,
            title: 'تذكير بصيام الأيام القمرية',
            body: 'غداً ${hijri.hDay} $monthName من الأيام البيض المباركة',
            scheduledDate: remindDateTime,
            notificationDetails: _fastingNotificationDetails(),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
      }
    }

    // 3. Special Days / الأيام الخاصة (IDs 220..239)
    for (int id = 220; id < 240; id++) {
      await _plugin.cancel(id: id);
    }
    if (settings.fastingSpecialDaysNotifEnabled) {
      final now = tz.TZDateTime.now(tz.local);
      int slot = 220;
      for (int offset = 0; offset < 90 && slot < 240; offset++) {
        final remindDay = DateTime(now.year, now.month, now.day).add(Duration(days: offset));
        final remindDateTime = tz.TZDateTime(
          tz.local,
          remindDay.year,
          remindDay.month,
          remindDay.day,
          hour,
          minute,
        );
        if (!remindDateTime.isAfter(now)) continue;

        final tomorrow = remindDay.add(const Duration(days: 1));
        final occasion = getSpecialFastingOccasion(tomorrow);
        if (occasion != null) {
          await _plugin.zonedSchedule(
            id: slot++,
            title: 'تذكير بصيام $occasion غداً',
            body: 'اغتنم فضل صيام $occasion وجدّد نيتك لله تعالى',
            scheduledDate: remindDateTime,
            notificationDetails: _fastingNotificationDetails(),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
      }
    }
  }

  /// Returns the Hijri special fasting occasion name if [date] is one, else null.
  static String? getSpecialFastingOccasion(DateTime date) {
    final hijri = HijriCalendar.fromDate(date);
    if (hijri.hMonth == 1 && hijri.hDay == 9) return 'يوم تاسوعاء';
    if (hijri.hMonth == 1 && hijri.hDay == 10) return 'يوم عاشوراء';
    if (hijri.hMonth == 12 && hijri.hDay == 9) return 'يوم عرفة';
    if (hijri.hMonth == 12 && hijri.hDay >= 1 && hijri.hDay <= 8) {
      return 'أيام عشر ذي الحجة';
    }
    if (hijri.hMonth == 10 && hijri.hDay >= 2 && hijri.hDay <= 7) {
      return 'الست من شوال';
    }
    return null;
  }

  (int, int) _parseTime(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 12;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    return (h.clamp(0, 23), m.clamp(0, 59));
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  tz.TZDateTime _nextInstanceOfWeekday(int weekday, int hour, int minute) {
    var scheduled = _nextInstanceOfTime(hour, minute);
    while (scheduled.weekday != weekday) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
