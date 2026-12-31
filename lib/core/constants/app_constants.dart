class AppConstants {
  AppConstants._();

  static const String appName = 'حاسبوا';
  static const String appNameEn = 'Islamic Daily Tracker';

  // Prayer Names
  static const List<String> prayerNames = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  static const List<String> prayerNamesEn = [
    'fajr',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
  ];

  // Default Worship Items - Organized across the 4 main categories.
  // 'key' is a STABLE seed key stored in worships.seed_key. Never change or
  // reuse a key: it is how upgrades detect defaults (and user-deleted ones).
  static const List<Map<String, dynamic>> defaultWorships = [
    // 1. الصلاة
    {
      'key': 'congregation',
      'name': 'الصلاة في جماعة',
      'type': 'counter',
      'category': 'prayer',
      'icon': 'mosque',
      'target': 5,
    },
    {
      'key': 'takbirat_ihram',
      'name': 'تكبيرة الإحرام',
      'type': 'counter',
      'category': 'prayer',
      'icon': 'prayer',
      'target': 5,
    },
    {
      'key': 'first_row',
      'name': 'الصف الأول',
      'type': 'counter',
      'category': 'prayer',
      'icon': 'prayer',
      'target': 5,
    },
    {
      'key': 'nawafil',
      'name': 'النوافل',
      'type': 'counter',
      'category': 'prayer',
      'icon': 'prayer',
      'target': 12,
    },
    {
      'key': 'duha',
      'name': 'صلاة الضحى',
      'type': 'boolean',
      'category': 'prayer',
      'icon': 'sun',
    },
    {
      'key': 'qiyam',
      'name': 'القيام',
      'type': 'boolean',
      'category': 'prayer',
      'icon': 'moon',
    },
    {
      'key': 'witr',
      'name': 'الوتر',
      'type': 'boolean',
      'category': 'prayer',
      'icon': 'moon',
    },

    // 2. القرآن والأذكار والدعاء
    {
      'key': 'quran_wird',
      'name': 'ورد القرآن',
      'type': 'boolean',
      'category': 'quran',
      'icon': 'quran',
    },
    {
      'key': 'azkar_sabah',
      'name': 'أذكار الصباح',
      'type': 'boolean',
      'category': 'azkar',
      'icon': 'sunrise',
    },
    {
      'key': 'azkar_masaa',
      'name': 'أذكار المساء',
      'type': 'boolean',
      'category': 'azkar',
      'icon': 'sunset',
    },
    {
      'key': 'azkar_nawm',
      'name': 'أذكار النوم',
      'type': 'boolean',
      'category': 'azkar',
      'icon': 'sleep',
    },
    {
      'key': 'dua',
      'name': 'الدعاء',
      'type': 'boolean',
      'category': 'dua',
      'icon': 'hands',
    },

    // 3. الصيام
    {
      'key': 'fast_monday',
      'name': 'صيام الاثنين',
      'type': 'boolean',
      'category': 'fasting',
      'icon': 'fasting',
    },
    {
      'key': 'fast_thursday',
      'name': 'صيام الخميس',
      'type': 'boolean',
      'category': 'fasting',
      'icon': 'fasting',
    },
    {
      'key': 'fast_white_days',
      'name': 'الأيام القمرية',
      'type': 'boolean',
      'category': 'fasting',
      'icon': 'fasting',
    },
    {
      'key': 'fast_special_days',
      'name': 'الأيام الخاصة (عاشوراء وغيرها)',
      'type': 'boolean',
      'category': 'fasting',
      'icon': 'fasting',
    },
    {
      'key': 'voluntary_fasting',
      'name': 'صيام التطوع',
      'type': 'boolean',
      'category': 'fasting',
      'icon': 'fasting',
    },

    // 4. عبادات أخرى
    {
      'key': 'knowledge_lesson',
      'name': 'درس علمي',
      'type': 'boolean',
      'category': 'general',
      'icon': 'knowledge',
    },
    {
      'key': 'sadaqa',
      'name': 'الصدقة',
      'type': 'boolean',
      'category': 'charity',
      'icon': 'charity',
    },
    {
      'key': 'secret_deed',
      'name': 'عمل خفي',
      'type': 'boolean',
      'category': 'general',
      'icon': 'secret',
    },
    {
      'key': 'shuruq_sitting',
      'name': 'جلسة الشروق',
      'type': 'boolean',
      'category': 'general',
      'icon': 'sunrise',
    },
    {
      'key': 'time_management',
      'name': 'تنظيم الوقت',
      'type': 'boolean',
      'category': 'general',
      'icon': 'clock',
    },
    {
      'key': 'tawba',
      'name': 'التوبة',
      'type': 'boolean',
      'category': 'general',
      'icon': 'heart',
    },
    {
      'key': 'daily_muhasaba',
      'name': 'المحاسبة اليومية',
      'type': 'boolean',
      'category': 'general',
      'icon': 'review',
    },
    {
      'key': 'shukr',
      'name': 'الشكر',
      'type': 'boolean',
      'category': 'general',
      'icon': 'heart',
    },
  ];

  // Ramadan-specific worships
  static const List<Map<String, dynamic>> ramadanWorships = [
    {
      'key': 'ramadan_fasting',
      'name': 'الصيام',
      'type': 'boolean',
      'category': 'fasting',
      'icon': 'fasting',
    },
    {
      'key': 'ramadan_taraweeh',
      'name': 'صلاة التراويح',
      'type': 'boolean',
      'category': 'prayer',
      'icon': 'taraweeh',
    },
    // 'القيام' is already a default worship; it is not duplicated here (#27).
    {
      'key': 'ramadan_khatma',
      'name': 'ختمة القرآن',
      'type': 'quantity',
      'category': 'quran',
      'icon': 'quran',
      'target': 4,
    },
    {
      'key': 'ramadan_daily_sadaqa',
      'name': 'الصدقة اليومية',
      'type': 'boolean',
      'category': 'charity',
      'icon': 'charity',
    },
    {
      'key': 'ramadan_itikaf',
      'name': 'الاعتكاف',
      'type': 'boolean',
      'category': 'general',
      'icon': 'mosque',
    },
  ];

  // Azkar Categories & Awrad Ahl Al-Sunnah
  static const List<String> azkarCategories = [
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار النوم',
    'أذكار الاستيقاظ',
    'أذكار بعد الصلاة',
    'وِرْدُ الثناء والتمجيد',
    'وِرْدُ الاستعاذات والتحصين',
    'وِرْدُ الصلاة على النبي ﷺ',
    'وِرْدُ الاستغفار والتوبة',
    'وِرْدُ السؤالات وجوامع الدعاء',
    'وِرْدُ الكرب والهم والحزن',
    'وِرْدُ الرقية الشرعية والشفاء',
    'وِرْدُ الشكر والحمد',
    'أذكار متنوعة',
  ];

  // Database
  static const String dbName = 'islamic_tracker.db';
  static const int dbVersion = 15;
}
