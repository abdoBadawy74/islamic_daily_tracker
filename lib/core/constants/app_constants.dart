class AppConstants {
  AppConstants._();

  static const String appName = 'مِحْرَابُ الطَّاعَةِ';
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

  // Default Worship Items - Organized across the 4 main categories
  static const List<Map<String, dynamic>> defaultWorships = [
    // 1. الصلاة
    {'name': 'تكبيرة الإحرام', 'type': 'counter', 'category': 'prayer', 'icon': 'prayer', 'target': 5},
    {'name': 'الصف الأول', 'type': 'counter', 'category': 'prayer', 'icon': 'prayer', 'target': 5},
    {'name': 'الصلاة في جماعة', 'type': 'counter', 'category': 'prayer', 'icon': 'mosque', 'target': 5},
    {'name': 'النوافل', 'type': 'counter', 'category': 'prayer', 'icon': 'prayer', 'target': 12},
    {'name': 'صلاة الضحى', 'type': 'boolean', 'category': 'prayer', 'icon': 'sun'},
    {'name': 'القيام', 'type': 'boolean', 'category': 'prayer', 'icon': 'moon'},
    {'name': 'الوتر', 'type': 'boolean', 'category': 'prayer', 'icon': 'moon'},

    // 2. القرآن والأذكار والدعاء
    {'name': 'ورد القرآن', 'type': 'quantity', 'category': 'quran', 'icon': 'quran', 'target': 4},
    {'name': 'أذكار الصباح', 'type': 'boolean', 'category': 'azkar', 'icon': 'sunrise'},
    {'name': 'أذكار المساء', 'type': 'boolean', 'category': 'azkar', 'icon': 'sunset'},
    {'name': 'أذكار النوم', 'type': 'boolean', 'category': 'azkar', 'icon': 'sleep'},
    {'name': 'الدعاء', 'type': 'boolean', 'category': 'dua', 'icon': 'hands'},

    // 3. الصيام
    {'name': 'صيام الاثنين', 'type': 'boolean', 'category': 'fasting', 'icon': 'fasting'},
    {'name': 'صيام الخميس', 'type': 'boolean', 'category': 'fasting', 'icon': 'fasting'},
    {'name': 'الأيام القمرية', 'type': 'boolean', 'category': 'fasting', 'icon': 'fasting'},
    {'name': 'الأيام الخاصة (عاشوراء وغيرها)', 'type': 'boolean', 'category': 'fasting', 'icon': 'fasting'},

    // 4. عبادات أخرى
    {'name': 'الصدقة', 'type': 'boolean', 'category': 'charity', 'icon': 'charity'},
    {'name': 'عمل خفي', 'type': 'boolean', 'category': 'general', 'icon': 'secret'},
    {'name': 'جلسة الشروق', 'type': 'boolean', 'category': 'general', 'icon': 'sunrise'},
    {'name': 'تنظيم الوقت', 'type': 'boolean', 'category': 'general', 'icon': 'clock'},
    {'name': 'التوبة', 'type': 'boolean', 'category': 'general', 'icon': 'heart'},
    {'name': 'المحاسبة اليومية', 'type': 'boolean', 'category': 'general', 'icon': 'review'},
    {'name': 'الشكر', 'type': 'boolean', 'category': 'general', 'icon': 'heart'},
  ];

  // Ramadan-specific worships
  static const List<Map<String, dynamic>> ramadanWorships = [
    {'name': 'الصيام', 'type': 'boolean', 'category': 'fasting', 'icon': 'fasting'},
    {'name': 'صلاة التراويح', 'type': 'boolean', 'category': 'prayer', 'icon': 'taraweeh'},
    {'name': 'القيام', 'type': 'boolean', 'category': 'prayer', 'icon': 'moon'},
    {'name': 'ختمة القرآن', 'type': 'quantity', 'category': 'quran', 'icon': 'quran', 'target': 4},
    {'name': 'الصدقة اليومية', 'type': 'boolean', 'category': 'charity', 'icon': 'charity'},
    {'name': 'الاعتكاف', 'type': 'boolean', 'category': 'general', 'icon': 'mosque'},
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
  static const int dbVersion = 9;
}
