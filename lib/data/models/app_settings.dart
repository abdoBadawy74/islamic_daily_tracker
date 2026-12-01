class AppSettings {
  final String userName;
  final bool isRamadanMode;
  final int dailyQuranTarget;
  final int defaultDhikrTarget;

  // Prayer Notifications (keyed by prayer name: الفجر, الظهر, العصر, المغرب, العشاء)
  final Map<String, bool> prayerNotifEnabled;
  final Map<String, String> prayerNotifTimes; // HH:mm format
  final String shuruqTime; // HH:mm format

  // Fasting Notifications
  final bool fastingMonThuNotifEnabled;
  final bool fastingWhiteDaysNotifEnabled;
  final bool fastingSpecialDaysNotifEnabled;
  final String fastingNotifTime; // HH:mm format (evening before)

  static const Map<String, bool> defaultPrayerNotifEnabled = {
    'الفجر': false,
    'الظهر': false,
    'العصر': false,
    'المغرب': false,
    'العشاء': false,
  };

  static const Map<String, String> defaultPrayerNotifTimes = {
    'الفجر': '05:00',
    'الظهر': '12:00',
    'العصر': '15:30',
    'المغرب': '18:00',
    'العشاء': '19:30',
  };

  const AppSettings({
    this.userName = '',
    this.isRamadanMode = false,
    this.dailyQuranTarget = 20,
    this.defaultDhikrTarget = 100,
    this.prayerNotifEnabled = defaultPrayerNotifEnabled,
    this.prayerNotifTimes = defaultPrayerNotifTimes,
    this.shuruqTime = '06:25',
    this.fastingMonThuNotifEnabled = false,
    this.fastingWhiteDaysNotifEnabled = false,
    this.fastingSpecialDaysNotifEnabled = false,
    this.fastingNotifTime = '20:00',
  });

  AppSettings copyWith({
    String? userName,
    bool? isRamadanMode,
    int? dailyQuranTarget,
    int? defaultDhikrTarget,
    Map<String, bool>? prayerNotifEnabled,
    Map<String, String>? prayerNotifTimes,
    String? shuruqTime,
    bool? fastingMonThuNotifEnabled,
    bool? fastingWhiteDaysNotifEnabled,
    bool? fastingSpecialDaysNotifEnabled,
    String? fastingNotifTime,
  }) {
    return AppSettings(
      userName: userName ?? this.userName,
      isRamadanMode: isRamadanMode ?? this.isRamadanMode,
      dailyQuranTarget: dailyQuranTarget ?? this.dailyQuranTarget,
      defaultDhikrTarget: defaultDhikrTarget ?? this.defaultDhikrTarget,
      prayerNotifEnabled: prayerNotifEnabled ?? this.prayerNotifEnabled,
      prayerNotifTimes: prayerNotifTimes ?? this.prayerNotifTimes,
      shuruqTime: shuruqTime ?? this.shuruqTime,
      fastingMonThuNotifEnabled:
          fastingMonThuNotifEnabled ?? this.fastingMonThuNotifEnabled,
      fastingWhiteDaysNotifEnabled:
          fastingWhiteDaysNotifEnabled ?? this.fastingWhiteDaysNotifEnabled,
      fastingSpecialDaysNotifEnabled:
          fastingSpecialDaysNotifEnabled ?? this.fastingSpecialDaysNotifEnabled,
      fastingNotifTime: fastingNotifTime ?? this.fastingNotifTime,
    );
  }

  Map<String, String> toMap() {
    final map = <String, String>{
      'user_name': userName,
      'is_ramadan_mode': isRamadanMode ? '1' : '0',
      'daily_quran_target': dailyQuranTarget.toString(),
      'default_dhikr_target': defaultDhikrTarget.toString(),
      'shuruq_time': shuruqTime,
      'fasting_mon_thu_notif': fastingMonThuNotifEnabled ? '1' : '0',
      'fasting_white_days_notif': fastingWhiteDaysNotifEnabled ? '1' : '0',
      'fasting_special_days_notif': fastingSpecialDaysNotifEnabled ? '1' : '0',
      'fasting_notif_time': fastingNotifTime,
    };

    for (final entry in defaultPrayerNotifTimes.keys) {
      map['prayer_notif_enabled_$entry'] =
          (prayerNotifEnabled[entry] ?? false) ? '1' : '0';
      map['prayer_notif_time_$entry'] =
          prayerNotifTimes[entry] ?? defaultPrayerNotifTimes[entry]!;
    }
    return map;
  }

  factory AppSettings.fromMap(Map<String, String> map) {
    final enabledMap = <String, bool>{};
    final timesMap = <String, String>{};
    for (final entry in defaultPrayerNotifTimes.keys) {
      enabledMap[entry] = map['prayer_notif_enabled_$entry'] == '1';
      timesMap[entry] =
          map['prayer_notif_time_$entry'] ?? defaultPrayerNotifTimes[entry]!;
    }

    return AppSettings(
      userName: map['user_name'] ?? '',
      isRamadanMode: map['is_ramadan_mode'] == '1',
      dailyQuranTarget: int.tryParse(map['daily_quran_target'] ?? '20') ?? 20,
      defaultDhikrTarget: int.tryParse(map['default_dhikr_target'] ?? '100') ?? 100,
      prayerNotifEnabled: enabledMap,
      prayerNotifTimes: timesMap,
      shuruqTime: map['shuruq_time'] ?? '06:25',
      fastingMonThuNotifEnabled: map['fasting_mon_thu_notif'] == '1',
      fastingWhiteDaysNotifEnabled: map['fasting_white_days_notif'] == '1',
      fastingSpecialDaysNotifEnabled: map['fasting_special_days_notif'] == '1',
      fastingNotifTime: map['fasting_notif_time'] ?? '20:00',
    );
  }
}
