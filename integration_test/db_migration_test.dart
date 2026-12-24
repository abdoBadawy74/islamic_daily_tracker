// E2E: upgrading a real v9 database (as shipped before the fix) must keep
// all user data. Run:
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/db_migration_test.dart -d <device>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/main.dart' as app;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'e2e_helpers.dart';

/// Schema exactly as created by database_helper.dart at dbVersion 9.
const _v9Schema = <String>[
  r'''CREATE TABLE prayers (
        id TEXT PRIMARY KEY,
        prayer_name TEXT NOT NULL,
        state TEXT NOT NULL,
        date TEXT NOT NULL,
        UNIQUE(prayer_name, date)
      )''',
  r'''CREATE TABLE worships (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'general',
        icon_name TEXT DEFAULT 'default',
        target INTEGER,
        is_active INTEGER NOT NULL DEFAULT 1,
        is_ramadan_only INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )''',
  r'''CREATE TABLE daily_records (
        id TEXT PRIMARY KEY,
        worship_id TEXT NOT NULL,
        date TEXT NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        current_value INTEGER NOT NULL DEFAULT 0,
        target_value INTEGER NOT NULL DEFAULT 1,
        notes TEXT,
        UNIQUE(worship_id, date)
      )''',
  r'''CREATE TABLE quran_progress (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL UNIQUE,
        surah_number INTEGER,
        ayah_number INTEGER,
        pages_read INTEGER NOT NULL DEFAULT 0,
        daily_target INTEGER NOT NULL DEFAULT 20,
        last_surah_name TEXT,
        notes TEXT
      )''',
  r'''CREATE TABLE azkar_categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        icon_name TEXT DEFAULT 'default'
      )''',
  r'''CREATE TABLE azkar_items (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        text TEXT NOT NULL,
        repetitions INTEGER NOT NULL DEFAULT 1,
        current_count INTEGER NOT NULL DEFAULT 0,
        source TEXT,
        virtue TEXT,
        FOREIGN KEY (category_id) REFERENCES azkar_categories(id)
      )''',
  r'''CREATE TABLE azkar_progress (
        id TEXT PRIMARY KEY,
        azkar_item_id TEXT NOT NULL,
        date TEXT NOT NULL,
        completed_count INTEGER NOT NULL DEFAULT 0,
        target_count INTEGER NOT NULL DEFAULT 1,
        UNIQUE(azkar_item_id, date)
      )''',
  r'''CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )''',
  r'''CREATE TABLE notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''',
];

/// Default worships as seeded by v9 (name, type, category, target, ramadanOnly).
const _v9Defaults = <List<Object?>>[
  ['تكبيرة الإحرام', 'counter', 'prayer', 5, 0],
  ['الصف الأول', 'counter', 'prayer', 5, 0],
  ['الصلاة في جماعة', 'counter', 'prayer', 5, 0],
  ['النوافل', 'counter', 'prayer', 12, 0],
  ['صلاة الضحى', 'boolean', 'prayer', null, 0],
  ['القيام', 'boolean', 'prayer', null, 0],
  ['الوتر', 'boolean', 'prayer', null, 0],
  ['ورد القرآن', 'quantity', 'quran', 4, 0],
  ['أذكار الصباح', 'boolean', 'azkar', null, 0],
  ['أذكار المساء', 'boolean', 'azkar', null, 0],
  ['أذكار النوم', 'boolean', 'azkar', null, 0],
  ['الدعاء', 'boolean', 'dua', null, 0],
  ['صيام الاثنين', 'boolean', 'fasting', null, 0],
  ['صيام الخميس', 'boolean', 'fasting', null, 0],
  ['الأيام القمرية', 'boolean', 'fasting', null, 0],
  ['الأيام الخاصة (عاشوراء وغيرها)', 'boolean', 'fasting', null, 0],
  ['الصدقة', 'boolean', 'charity', null, 0],
  ['عمل خفي', 'boolean', 'general', null, 0],
  ['جلسة الشروق', 'boolean', 'general', null, 0],
  ['تنظيم الوقت', 'boolean', 'general', null, 0],
  ['التوبة', 'boolean', 'general', null, 0],
  ['المحاسبة اليومية', 'boolean', 'general', null, 0],
  ['الشكر', 'boolean', 'general', null, 0],
  ['الصيام', 'boolean', 'fasting', null, 1],
  ['صلاة التراويح', 'boolean', 'prayer', null, 1],
  ['القيام', 'boolean', 'prayer', null, 1],
  ['ختمة القرآن', 'quantity', 'quran', 4, 1],
  ['الصدقة اليومية', 'boolean', 'charity', null, 1],
  ['الاعتكاف', 'boolean', 'general', null, 1],
];

Future<void> _createV9Database() async {
  final path = p.join(await getDatabasesPath(), AppConstants.dbName);
  await deleteDatabase(path);
  final db = await openDatabase(path, version: 9, onCreate: (db, _) async {
    for (final sql in _v9Schema) {
      await db.execute(sql);
    }
  });
  final now = DateTime(2026, 11, 1).toIso8601String();
  for (var i = 0; i < _v9Defaults.length; i++) {
    final d = _v9Defaults[i];
    // The user deleted 'الوتر' before upgrading.
    if (d[0] == 'الوتر') continue;
    final ramadan = d[4] == 1;
    await db.insert('worships', {
      'id': ramadan ? 'v9-r-$i' : 'v9-$i',
      'name': d[0],
      'type': d[1],
      'category': d[2],
      'icon_name': 'default',
      'target': d[3],
      'is_active': 1,
      'is_ramadan_only': ramadan ? 1 : 0,
      'sort_order': i,
      'created_at': now,
    });
  }
  // A custom worship with history.
  await db.insert('worships', {
    'id': 'custom-1',
    'name': 'قراءة كتاب',
    'type': 'boolean',
    'category': 'general',
    'icon_name': 'default',
    'target': null,
    'is_active': 1,
    'is_ramadan_only': 0,
    'sort_order': 99,
    'created_at': now,
  });
  Future<void> rec(String id, String wid, String date, int done, int value) =>
      db.insert('daily_records', {
        'id': id,
        'worship_id': wid,
        'date': date,
        'is_completed': done,
        'current_value': value,
        'target_value': 1,
      });
  await rec('r1', 'custom-1', '2026-12-01', 1, 1);
  await rec('r2', 'custom-1', '2026-12-02', 1, 1);
  await rec('r3', 'v9-3', '2026-12-01', 0, 7); // النوافل 7/12
  await rec('r4', 'v9-r-25', '2026-12-03', 1, 1); // Ramadan copy of القيام
  // Quarters logged on the home card, which v9 kept out of quran_progress.
  final wird = (await db.query(
    'worships',
    columns: ['id'],
    where: "name = 'ورد القرآن'",
  )).first['id'] as String;
  await rec('q1', wird, '2026-12-01', 1, 4);
  await rec('q2', wird, '2026-12-02', 0, 2);
  await db.insert('quran_progress', {
    'id': 'qp2',
    'date': '2026-12-02',
    'pages_read': 5,
    'last_surah_name': 'البقرة',
  });
  await db.insert('prayers', {
    'id': 'p1',
    'prayer_name': 'الفجر',
    'state': 'onTime',
    'date': '2026-12-01',
  });
  await db.close();
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('v9 -> current upgrade keeps user data', (t) async {
    await _createV9Database();

    app.main();
    final e2e = E2E(t, binding);
    e2e.captureErrors();
    await e2e.waitForHome();

    Future<void> verify(String phase) async {
      final custom = await e2e.q("SELECT id FROM worships WHERE name='قراءة كتاب'");
      expect(custom.map((r) => r['id']), ['custom-1'], reason: '$phase: custom worship kept with same id');
      final customRecs = await e2e.q("SELECT COUNT(*) c FROM daily_records WHERE worship_id='custom-1'");
      expect(customRecs.first['c'], 2, reason: '$phase: custom history kept');
      final nawafil = await e2e.q("SELECT r.current_value v, w.id wid FROM daily_records r JOIN worships w ON w.id=r.worship_id WHERE w.name='النوافل'");
      expect(nawafil.single['wid'], 'v9-3', reason: '$phase: default keeps its id');
      expect(nawafil.single['v'], 7, reason: '$phase: default history kept');
      final witr = await e2e.q("SELECT id FROM worships WHERE name='الوتر'");
      expect(witr, isEmpty, reason: '$phase: user-deleted default not re-added');
      final qiyam = await e2e.q("SELECT id FROM worships WHERE name='القيام'");
      expect(qiyam.length, 1, reason: '$phase: duplicate القيام merged');
      final qiyamRec = await e2e.q("SELECT is_completed FROM daily_records WHERE worship_id='${qiyam.single['id']}' AND date='2026-12-03'");
      expect(qiyamRec.single['is_completed'], 1, reason: '$phase: Ramadan القيام history merged');
      final orphans = await e2e.q('SELECT COUNT(*) c FROM daily_records r LEFT JOIN worships w ON w.id=r.worship_id WHERE w.id IS NULL');
      expect(orphans.first['c'], 0, reason: '$phase: no orphaned records');
      final quran = await e2e.q('SELECT date, pages_read p, last_surah_name s FROM quran_progress ORDER BY date');
      expect(quran.map((r) => (r['date'], r['p'], r['s'])),
          [('2026-12-01', 4, null), ('2026-12-02', 5, 'البقرة')],
          reason: '$phase: home quarters copied, higher Quran value kept');
      final prayers = await e2e.q('SELECT COUNT(*) c FROM prayers');
      expect(prayers.first['c'], 1, reason: '$phase: prayer log kept');
      final version = await e2e.q('PRAGMA user_version');
      expect(version.first.values.first, AppConstants.dbVersion);
    }

    await verify('after upgrade');
    await e2e.shot('migration_home');

    // The custom worship is visible in its category.
    await e2e.tapText('عبادات أخرى');
    expect(find.text('قراءة كتاب'), findsOneWidget);
    await e2e.shot('migration_custom_visible');
    await e2e.back();

    // Re-opening the database (what every app launch does) changes nothing.
    await DatabaseHelper().close();
    await DatabaseHelper().database;
    await verify('after reopen');

    e2e.expectNoErrors();
  }, timeout: const Timeout(Duration(minutes: 5)));
}
