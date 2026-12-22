class AppSettings {
  final String userName;
  final bool isRamadanMode;
  final int dailyQuranTarget;
  final int defaultDhikrTarget;

  // Location Settings (used for automatic prayer times & Qibla)
  final double latitude;
  final double longitude;
  final String locationName;
  final bool autoLocationEnabled;

  // Automatic Prayer & Fasting Notifications (enabled by default)
  final Map<String, bool> prayerNotifEnabled;
  final bool fastingMonThuNotifEnabled;
  final bool fastingWhiteDaysNotifEnabled;
  final bool fastingSpecialDaysNotifEnabled;
  final String fastingNotifTime; // HH:mm format (evening before)

  // Adhan Audio Settings
  final bool adhanEnabled;
  final String selectedAdhanKey; // 'adhan_qatami' | 'adhan_afasy' | 'adhan_hamathani' | 'custom'
  final String customAdhanPath;
  final String customAdhanName;
  final String customIqamaPath;
  final String customIqamaName;

  // Prayer-time calculation & Hijri adjustment
  /// One of: egyptian, ummAlQura, muslimWorldLeague, karachi, northAmerica,
  /// dubai, kuwait, qatar, singapore, turkey, moonsightingCommittee.
  final String calculationMethod;
  /// 'shafi' or 'hanafi' (affects Asr only).
  final String madhab;
  /// Days added to the computed Umm al-Qura Hijri date (-2..2) for moon-sighting countries.
  final int hijriAdjustment;
  /// True once the user dismissed or completed the in-app permissions prompt.
  final bool permissionsPromptHandled;

  static const Map<String, bool> defaultPrayerNotifEnabled = {
    'الفجر': true,
    'الظهر': true,
    'العصر': true,
    'المغرب': true,
    'العشاء': true,
  };

  const AppSettings({
    this.userName = '',
    this.isRamadanMode = false,
    this.dailyQuranTarget = 20,
    this.defaultDhikrTarget = 100,
    this.latitude = 30.0444,
    this.longitude = 31.2357,
    this.locationName = 'القاهرة، مصر',
    this.autoLocationEnabled = true,
    this.prayerNotifEnabled = defaultPrayerNotifEnabled,
    this.fastingMonThuNotifEnabled = true,
    this.fastingWhiteDaysNotifEnabled = true,
    this.fastingSpecialDaysNotifEnabled = true,
    this.fastingNotifTime = '20:00',
    this.adhanEnabled = true,
    this.selectedAdhanKey = 'adhan_qatami',
    this.customAdhanPath = '',
    this.customAdhanName = '',
    this.customIqamaPath = '',
    this.customIqamaName = '',
    this.calculationMethod = 'egyptian',
    this.madhab = 'shafi',
    this.hijriAdjustment = 0,
    this.permissionsPromptHandled = false,
  });

  AppSettings copyWith({
    String? userName,
    bool? isRamadanMode,
    int? dailyQuranTarget,
    int? defaultDhikrTarget,
    double? latitude,
    double? longitude,
    String? locationName,
    bool? autoLocationEnabled,
    Map<String, bool>? prayerNotifEnabled,
    bool? fastingMonThuNotifEnabled,
    bool? fastingWhiteDaysNotifEnabled,
    bool? fastingSpecialDaysNotifEnabled,
    String? fastingNotifTime,
    bool? adhanEnabled,
    String? selectedAdhanKey,
    String? customAdhanPath,
    String? customAdhanName,
    String? customIqamaPath,
    String? customIqamaName,
    String? calculationMethod,
    String? madhab,
    int? hijriAdjustment,
    bool? permissionsPromptHandled,
  }) {
    return AppSettings(
      userName: userName ?? this.userName,
      isRamadanMode: isRamadanMode ?? this.isRamadanMode,
      dailyQuranTarget: dailyQuranTarget ?? this.dailyQuranTarget,
      defaultDhikrTarget: defaultDhikrTarget ?? this.defaultDhikrTarget,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationName: locationName ?? this.locationName,
      autoLocationEnabled: autoLocationEnabled ?? this.autoLocationEnabled,
      prayerNotifEnabled: prayerNotifEnabled ?? this.prayerNotifEnabled,
      fastingMonThuNotifEnabled:
          fastingMonThuNotifEnabled ?? this.fastingMonThuNotifEnabled,
      fastingWhiteDaysNotifEnabled:
          fastingWhiteDaysNotifEnabled ?? this.fastingWhiteDaysNotifEnabled,
      fastingSpecialDaysNotifEnabled:
          fastingSpecialDaysNotifEnabled ?? this.fastingSpecialDaysNotifEnabled,
      fastingNotifTime: fastingNotifTime ?? this.fastingNotifTime,
      adhanEnabled: adhanEnabled ?? this.adhanEnabled,
      selectedAdhanKey: selectedAdhanKey ?? this.selectedAdhanKey,
      customAdhanPath: customAdhanPath ?? this.customAdhanPath,
      customAdhanName: customAdhanName ?? this.customAdhanName,
      customIqamaPath: customIqamaPath ?? this.customIqamaPath,
      customIqamaName: customIqamaName ?? this.customIqamaName,
      calculationMethod: calculationMethod ?? this.calculationMethod,
      madhab: madhab ?? this.madhab,
      hijriAdjustment: hijriAdjustment ?? this.hijriAdjustment,
      permissionsPromptHandled:
          permissionsPromptHandled ?? this.permissionsPromptHandled,
    );
  }

  Map<String, String> toMap() {
    final map = <String, String>{
      'user_name': userName,
      'is_ramadan_mode': isRamadanMode ? '1' : '0',
      'daily_quran_target': dailyQuranTarget.toString(),
      'default_dhikr_target': defaultDhikrTarget.toString(),
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'location_name': locationName,
      'auto_location_enabled': autoLocationEnabled ? '1' : '0',
      'fasting_mon_thu_notif': fastingMonThuNotifEnabled ? '1' : '0',
      'fasting_white_days_notif': fastingWhiteDaysNotifEnabled ? '1' : '0',
      'fasting_special_days_notif': fastingSpecialDaysNotifEnabled ? '1' : '0',
      'fasting_notif_time': fastingNotifTime,
      'adhan_enabled': adhanEnabled ? '1' : '0',
      'selected_adhan_key': selectedAdhanKey,
      'custom_adhan_path': customAdhanPath,
      'custom_adhan_name': customAdhanName,
      'custom_iqama_path': customIqamaPath,
      'custom_iqama_name': customIqamaName,
      'calculation_method': calculationMethod,
      'madhab': madhab,
      'hijri_adjustment': hijriAdjustment.toString(),
      'permissions_prompt_handled': permissionsPromptHandled ? '1' : '0',
    };

    for (final name in defaultPrayerNotifEnabled.keys) {
      map['prayer_notif_enabled_$name'] =
          (prayerNotifEnabled[name] ?? true) ? '1' : '0';
    }
    return map;
  }

  factory AppSettings.fromMap(Map<String, String> map) {
    final enabledMap = <String, bool>{};
    for (final name in defaultPrayerNotifEnabled.keys) {
      final raw = map['prayer_notif_enabled_$name'];
      enabledMap[name] = raw == null ? true : raw == '1';
    }

    return AppSettings(
      userName: map['user_name'] ?? '',
      isRamadanMode: map['is_ramadan_mode'] == '1',
      dailyQuranTarget: int.tryParse(map['daily_quran_target'] ?? '20') ?? 20,
      defaultDhikrTarget: int.tryParse(map['default_dhikr_target'] ?? '100') ?? 100,
      latitude: double.tryParse(map['latitude'] ?? '') ?? 30.0444,
      longitude: double.tryParse(map['longitude'] ?? '') ?? 31.2357,
      locationName: map['location_name'] ?? 'القاهرة، مصر',
      autoLocationEnabled: map['auto_location_enabled'] != '0',
      prayerNotifEnabled: enabledMap,
      fastingMonThuNotifEnabled: map['fasting_mon_thu_notif'] != '0',
      fastingWhiteDaysNotifEnabled: map['fasting_white_days_notif'] != '0',
      fastingSpecialDaysNotifEnabled: map['fasting_special_days_notif'] != '0',
      fastingNotifTime: map['fasting_notif_time'] ?? '20:00',
      adhanEnabled: map['adhan_enabled'] != '0',
      selectedAdhanKey: map['selected_adhan_key'] ?? 'adhan_qatami',
      customAdhanPath: map['custom_adhan_path'] ?? '',
      customAdhanName: map['custom_adhan_name'] ?? '',
      customIqamaPath: map['custom_iqama_path'] ?? '',
      customIqamaName: map['custom_iqama_name'] ?? '',
      calculationMethod: map['calculation_method'] ?? 'egyptian',
      madhab: map['madhab'] ?? 'shafi',
      hijriAdjustment:
          (int.tryParse(map['hijri_adjustment'] ?? '0') ?? 0).clamp(-2, 2),
      permissionsPromptHandled: map['permissions_prompt_handled'] == '1',
    );
  }
}
