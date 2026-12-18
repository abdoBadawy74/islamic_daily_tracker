import 'dart:io';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final ap.AudioPlayer _adhanPlayer = ap.AudioPlayer();
  final ja.AudioPlayer _previewPlayer = ja.AudioPlayer();
  static const MethodChannel _adhanChannel =
      MethodChannel('com.islamictracker/adhan_alarm');
  bool _initialized = false;
  String _activeCustomAdhanPath = '';

  static const Map<String, String> builtInAdhans = {
    'adhan_qatami': 'أذان الشيخ ناصر القطامي',
    'adhan_afasy': 'أذان الشيخ مشاري العفاسي',
    'adhan_hamathani': 'أذان الشيخ ماجد الهمثاني',
  };

  static const String _prayerChannelDesc = 'تنبيهات أوقات الصلوات الخمس والأذان';

  static const String _prayerSilentChannelId = 'prayer_silent_reminders_v3';
  static const String _prayerSilentChannelName = 'تنبيهات الصلوات (بدون صوت)';

  static const String _fastingChannelId = 'fasting_reminders_v2';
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

    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (details) async {
        if (details.payload == 'prayer_adhan' &&
            _activeCustomAdhanPath.isNotEmpty) {
          await playCustomAdhanFile(_activeCustomAdhanPath);
        }
      },
    );

    try {
      await _adhanPlayer.setAudioContext(
        ap.AudioContext(
          android: const ap.AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: true,
            contentType: ap.AndroidContentType.music,
            usageType: ap.AndroidUsageType.media,
            audioFocus: ap.AndroidAudioFocus.gainTransient,
          ),
        ),
      );
    } catch (_) {}

    _initialized = true;
  }

  void _configureLocalTimeZone() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final nowOffset = DateTime.now().timeZoneOffset;
    for (final location in tz.timeZoneDatabase.locations.values) {
      if (location.timeZone(nowMs).offset == nowOffset) {
        tz.setLocalLocation(location);
        return;
      }
    }
    try {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    } catch (_) {}
  }

  Future<bool> requestPermissions() async {
    await init();
    bool granted = true;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final notifGranted = await androidImpl?.requestNotificationsPermission();
      await androidImpl?.requestExactAlarmsPermission();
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

  Future<AndroidScheduleMode> _getScheduleMode() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact = await androidImpl?.canScheduleExactNotifications() ?? false;
      if (canExact) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> _ensurePrayerChannel(AppSettings settings) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return;

    if (!settings.adhanEnabled) {
      await androidImpl.createNotificationChannel(
        const AndroidNotificationChannel(
          _prayerSilentChannelId,
          _prayerSilentChannelName,
          description: _prayerChannelDesc,
          importance: Importance.max,
          playSound: false,
          enableVibration: true,
        ),
      );
      return;
    }

    final rawKey = builtInAdhans.containsKey(settings.selectedAdhanKey)
        ? settings.selectedAdhanKey
        : 'adhan_qatami';
    final channelId = 'prayer_${rawKey}_v6';
    final channelName = 'أذان الصلاة (${builtInAdhans[rawKey]})';

    await androidImpl.createNotificationChannel(
      AndroidNotificationChannel(
        channelId,
        channelName,
        description: _prayerChannelDesc,
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(rawKey),
        enableVibration: true,
        bypassDnd: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );
  }

  NotificationDetails _prayerNotificationDetails(AppSettings settings) {
    final withSound = settings.adhanEnabled;
    if (!withSound) {
      return const NotificationDetails(
        android: AndroidNotificationDetails(
          _prayerSilentChannelId,
          _prayerSilentChannelName,
          channelDescription: _prayerChannelDesc,
          importance: Importance.max,
          priority: Priority.max,
          playSound: false,
          enableVibration: true,
        ),
        iOS: DarwinNotificationDetails(presentSound: false),
      );
    }

    final rawKey = builtInAdhans.containsKey(settings.selectedAdhanKey)
        ? settings.selectedAdhanKey
        : 'adhan_qatami';
    final channelId = 'prayer_${rawKey}_v6';
    final channelName = 'أذان الصلاة (${builtInAdhans[rawKey]})';

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: _prayerChannelDesc,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(rawKey),
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
      iOS: const DarwinNotificationDetails(presentSound: true),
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
        playSound: true,
        enableVibration: true,
      ),
      iOS: DarwinNotificationDetails(),
    );
  }

  Future<void> syncAllNotifications(AppSettings settings) async {
    await init();
    await _ensurePrayerChannel(settings);
    _activeCustomAdhanPath =
        (settings.adhanEnabled && settings.selectedAdhanKey == 'custom')
            ? settings.customAdhanPath
            : '';
    final scheduleMode = await _getScheduleMode();
    await _syncPrayerNotifications(settings, scheduleMode);
    await _syncFastingNotifications(settings, scheduleMode);
  }

  Future<void> showFcmNotification({
    required String title,
    required String body,
  }) async {
    await init();
    await _plugin.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title,
      body: body,
      notificationDetails: _fastingNotificationDetails(),
    );
  }

  Future<void> sendTestNotification(AppSettings settings) async {
    await init();
    await requestPermissions();
    await _ensurePrayerChannel(settings);

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _adhanChannel.invokeMethod('testAdhanNow', {
          'adhanKey': settings.selectedAdhanKey,
          'customPath': settings.customAdhanPath,
          'adhanEnabled': settings.adhanEnabled,
        });
        return;
      } catch (_) {}
    }

    await _plugin.show(
      id: 999,
      title: 'حان الآن وقت صلاة الظهر (تجربة)',
      body: 'حيّ على الصلاة، حيّ على الفلاح • لا تنسَ تسجيل صلاتك',
      notificationDetails: _prayerNotificationDetails(settings),
      payload: 'prayer_adhan',
    );
  }

  Future<void> _safeZonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode scheduleMode,
    DateTimeComponents? matchDateTimeComponents,
    String? payload,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: scheduleMode,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
    } catch (_) {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
    }
  }

  Future<void> playBuiltInAdhan(String key) async {
    await stopAdhanPreview();
    await _adhanPlayer.play(ap.AssetSource('audio/$key.mp3'));
  }

  Future<bool> playDefaultIqama() async {
    await stopAdhanPreview();
    try {
      await _previewPlayer.setAsset('assets/audio/iqama_hosary.mp3');
      await _previewPlayer.play();
      return true;
    } catch (_) {
      try {
        await _adhanPlayer.play(ap.AssetSource('audio/iqama_hosary.mp3'));
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// Streams an online Adhan URL for preview before downloading (handles redirects via just_audio).
  Future<bool> playAdhanUrl(String url) async {
    await stopAdhanPreview();
    try {
      await _previewPlayer.setUrl(url).timeout(const Duration(seconds: 20));
      await _previewPlayer.play();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> playCustomAdhanFile(String filePath) async {
    if (filePath.isEmpty || !File(filePath).existsSync()) return;
    await stopAdhanPreview();
    try {
      await _previewPlayer.setFilePath(filePath);
      await _previewPlayer.play();
    } catch (_) {
      await _adhanPlayer.play(ap.DeviceFileSource(filePath));
    }
  }

  Future<void> stopAdhanPreview() async {
    try {
      await _adhanPlayer.stop();
    } catch (_) {}
    try {
      await _previewPlayer.stop();
    } catch (_) {}
  }

  Future<void> _syncPrayerNotifications(
    AppSettings settings,
    AndroidScheduleMode scheduleMode,
  ) async {
    final calculatedTimes = PrayerTimeService.getPrayerTimes(
      settings.latitude,
      settings.longitude,
    );

    for (int i = 0; i < AppConstants.prayerNames.length; i++) {
      final prayer = AppConstants.prayerNames[i];
      final id = 100 + i;
      final preId = 300 + i;
      final iqamaId = 400 + i;
      final nativeAdhanId = 500 + i;
      final nativePreId = 600 + i;
      final nativeIqamaId = 700 + i;
      final enabled = settings.prayerNotifEnabled[prayer] ?? true;

      await _plugin.cancel(id: id);
      await _plugin.cancel(id: preId);
      await _plugin.cancel(id: iqamaId);
      if (defaultTargetPlatform == TargetPlatform.android) {
        for (final nId in [nativeAdhanId, nativePreId, nativeIqamaId]) {
          try {
            await _adhanChannel.invokeMethod('cancelPrayerAdhan', {'id': nId});
          } catch (_) {}
        }
      }
      if (!enabled) continue;

      final dt = calculatedTimes[prayer]!;
      final scheduled = _nextInstanceOfTime(dt.hour, dt.minute);
      final preDt = dt.subtract(const Duration(minutes: 15));
      final preScheduled = _nextInstanceOfTime(preDt.hour, preDt.minute);
      final iqamaDt = dt.add(const Duration(minutes: 15));
      final iqamaScheduled = _nextInstanceOfTime(iqamaDt.hour, iqamaDt.minute);

      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          // 1. Native Adhan at prayer time
          await _adhanChannel.invokeMethod('schedulePrayerAdhan', {
            'id': nativeAdhanId,
            'triggerAtMillis': scheduled.millisecondsSinceEpoch,
            'prayerName': prayer,
            'adhanKey': settings.selectedAdhanKey,
            'customPath': settings.customAdhanPath,
            'adhanEnabled': settings.adhanEnabled,
            'mode': 'adhan',
          });
          // 2. Spoken pre-prayer alert ("اقتربت صلاة ...") 15m before
          await _adhanChannel.invokeMethod('schedulePrayerAdhan', {
            'id': nativePreId,
            'triggerAtMillis': preScheduled.millisecondsSinceEpoch,
            'prayerName': prayer,
            'adhanKey': settings.selectedAdhanKey,
            'customPath': settings.customAdhanPath,
            'adhanEnabled': settings.adhanEnabled,
            'mode': 'pre_prayer',
          });
          // 3. Iqama ("قد قامت الصلاة") 15m after
          await _adhanChannel.invokeMethod('schedulePrayerAdhan', {
            'id': nativeIqamaId,
            'triggerAtMillis': iqamaScheduled.millisecondsSinceEpoch,
            'prayerName': prayer,
            'adhanKey': settings.selectedAdhanKey,
            'customPath': settings.customAdhanPath,
            'customIqamaPath': settings.customIqamaPath,
            'adhanEnabled': settings.adhanEnabled,
            'mode': 'iqama',
          });
          continue;
        } catch (_) {}
      }

      // Fallback for non-Android
      await _safeZonedSchedule(
        id: id,
        title: 'حان الآن وقت صلاة $prayer',
        body: 'حيّ على الصلاة، حيّ على الفلاح • لا تنسَ تسجيل صلاتك',
        scheduledDate: scheduled,
        notificationDetails: _prayerNotificationDetails(settings),
        scheduleMode: scheduleMode,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'prayer_adhan',
      );
      await _safeZonedSchedule(
        id: preId,
        title: 'اقتربت صلاة $prayer',
        body: 'متبقي 15 دقيقة على أذان $prayer',
        scheduledDate: preScheduled,
        notificationDetails: _fastingNotificationDetails(),
        scheduleMode: scheduleMode,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      await _safeZonedSchedule(
        id: iqamaId,
        title: 'حان الآن وقت إقامة صلاة $prayer',
        body: 'قد قامت الصلاة • «الصلاة خير موضوع»',
        scheduledDate: iqamaScheduled,
        notificationDetails: _fastingNotificationDetails(),
        scheduleMode: scheduleMode,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  Future<void> _syncFastingNotifications(
    AppSettings settings,
    AndroidScheduleMode scheduleMode,
  ) async {
    final time = _parseTime(settings.fastingNotifTime);
    final hour = time.$1;
    final minute = time.$2;

    // 1. Monday & Thursday (IDs 200, 201) - remind on Sunday & Wednesday evening
    await _plugin.cancel(id: 200);
    await _plugin.cancel(id: 201);
    if (settings.fastingMonThuNotifEnabled) {
      await _safeZonedSchedule(
        id: 200,
        title: 'تذكير بصيام الاثنين غداً',
        body: 'تُعرض الأعمال يومي الاثنين والخميس، جدّد نيتك وتهيّأ للسحور',
        scheduledDate: _nextInstanceOfWeekday(DateTime.sunday, hour, minute),
        notificationDetails: _fastingNotificationDetails(),
        scheduleMode: scheduleMode,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
      await _safeZonedSchedule(
        id: 201,
        title: 'تذكير بصيام الخميس غداً',
        body: 'تُعرض الأعمال يومي الاثنين والخميس، جدّد نيتك وتهيّأ للسحور',
        scheduledDate: _nextInstanceOfWeekday(DateTime.wednesday, hour, minute),
        notificationDetails: _fastingNotificationDetails(),
        scheduleMode: scheduleMode,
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
        final remindDay =
            DateTime(now.year, now.month, now.day).add(Duration(days: offset));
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
            androidScheduleMode: scheduleMode,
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
        final remindDay =
            DateTime(now.year, now.month, now.day).add(Duration(days: offset));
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
            androidScheduleMode: scheduleMode,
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
