import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/data/datasources/local/authentic_azkar_data.dart';
import 'package:islamic_daily_tracker/data/datasources/local/awrad_ahl_sunnah_data.dart';
import 'package:islamic_daily_tracker/data/datasources/local/worship_seed_planner.dart';
import 'package:uuid/uuid.dart';

/// One bundled azkar category (stable [key] -> deterministic ids).
class _AzkarCategorySeed {
  final String key;
  final String name;
  final String icon;
  final List<Map<String, dynamic>> items;

  const _AzkarCategorySeed(this.key, this.name, this.icon, this.items);
}

/// SQLite access + schema management.
///
/// Data-safety rules (see review #1):
/// * Default worships are seeded only in [_onCreate]. Upgrades add missing
///   defaults by stable `seed_key`, never by name, and never re-add a default
///   the user deleted (`deleted_seed_keys`).
/// * Nothing here ever deletes user worships or `daily_records`.
/// * Azkar content is upserted with deterministic ids so `azkar_progress`
///   rows stay attached; it only re-syncs when the bundled content changes.
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  /// One shared open: concurrent callers await the same future, so the
  /// database is created/migrated exactly once.
  static Future<Database>? _database;
  final _uuid = const Uuid();

  static const String _azkarSignatureKey = 'azkar_signature';

  Future<Database> get database {
    final pending = _database ??= _initDatabase();
    // If opening fails, allow a retry on the next access.
    pending.then<void>((_) {}, onError: (Object _) {
      if (identical(_database, pending)) _database = null;
    });
    return pending;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.dbName);
    return await openDatabase(
      path,
      version: AppConstants.dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: _onOpen,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE prayers (
        id TEXT PRIMARY KEY,
        prayer_name TEXT NOT NULL,
        state TEXT NOT NULL,
        date TEXT NOT NULL,
        UNIQUE(prayer_name, date)
      )
    ''');

    await db.execute('''
      CREATE TABLE worships (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'general',
        icon_name TEXT DEFAULT 'default',
        target INTEGER,
        is_active INTEGER NOT NULL DEFAULT 1,
        is_ramadan_only INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        seed_key TEXT
      )
    ''');
    await _createSeedKeyIndex(db);

    await db.execute('''
      CREATE TABLE daily_records (
        id TEXT PRIMARY KEY,
        worship_id TEXT NOT NULL,
        date TEXT NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        current_value INTEGER NOT NULL DEFAULT 0,
        target_value INTEGER NOT NULL DEFAULT 1,
        notes TEXT,
        UNIQUE(worship_id, date)
      )
    ''');

    await db.execute('''
      CREATE TABLE quran_progress (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL UNIQUE,
        surah_number INTEGER,
        ayah_number INTEGER,
        pages_read INTEGER NOT NULL DEFAULT 0,
        daily_target INTEGER NOT NULL DEFAULT 20,
        last_surah_name TEXT,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE azkar_categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        icon_name TEXT DEFAULT 'default'
      )
    ''');

    await db.execute('''
      CREATE TABLE azkar_items (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        text TEXT NOT NULL,
        repetitions INTEGER NOT NULL DEFAULT 1,
        current_count INTEGER NOT NULL DEFAULT 0,
        source TEXT,
        virtue TEXT,
        FOREIGN KEY (category_id) REFERENCES azkar_categories(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE azkar_progress (
        id TEXT PRIMARY KEY,
        azkar_item_id TEXT NOT NULL,
        date TEXT NOT NULL,
        completed_count INTEGER NOT NULL DEFAULT 0,
        target_count INTEGER NOT NULL DEFAULT 1,
        UNIQUE(azkar_item_id, date)
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await _createNotesTable(db);
    await _createSeedTables(db);

    // Seed default worships (the only place defaults are bulk-inserted).
    await _insertMissingDefaultWorships(db);
    // Azkar are seeded by _onOpen (content-signature based upsert).
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // NOTE: versions < 10 used to delete and re-seed `worships` / azkar here,
    // which wiped user data. All of that is gone on purpose.
    if (oldVersion < 8) {
      await _createNotesTable(db);
      // One-off fixup kept from v8 (harmless: only touches 'التوبة').
      await db.rawUpdate(
        "UPDATE worships SET type = 'boolean', target = NULL WHERE name = 'التوبة'",
      );
    }
    if (oldVersion < 10) {
      // Only v9 guaranteed every default was seeded; for older installs a
      // missing default may simply never have existed, so don't mark it deleted.
      await _migrateToSeedKeys(db, markMissingAsDeleted: oldVersion >= 9);
    }
    if (oldVersion < 11) await _backfillQuranLog(db);
    if (oldVersion < 12) {
      await db.rawUpdate(
        "UPDATE worships SET sort_order = 0 WHERE seed_key = 'congregation'",
      );
      await db.rawUpdate(
        "UPDATE worships SET sort_order = 1 WHERE seed_key = 'takbirat_ihram'",
      );
      await db.rawUpdate(
        "UPDATE worships SET sort_order = 2 WHERE seed_key = 'first_row'",
      );
    }
    if (oldVersion < 13) {
      await db.rawUpdate(
        "UPDATE worships SET type = 'boolean', target = NULL WHERE seed_key = 'quran_wird' OR name = 'ورد القرآن'",
      );
    }
    if (oldVersion < 14) {
      const otherOrder = [
        'knowledge_lesson',
        'sadaqa',
        'secret_deed',
        'shuruq_sitting',
        'time_management',
        'tawba',
        'daily_muhasaba',
        'shukr',
      ];
      for (int i = 0; i < otherOrder.length; i++) {
        await db.rawUpdate(
          'UPDATE worships SET sort_order = ? WHERE seed_key = ?',
          [17 + i, otherOrder[i]],
        );
      }
    }
    if (oldVersion < 15) {
      await db.rawUpdate(
        "UPDATE worships SET name = 'درس علمي' WHERE seed_key = 'knowledge_lesson' OR name = 'درس علم'",
      );
    }
    // Future versions: just add new entries (with new keys) to
    // AppConstants.defaultWorships / ramadanWorships; they are inserted here.
    await _insertMissingDefaultWorships(db);
  }

  /// v10 -> v11: quarters logged on the home "ورد القرآن" card used to stay
  /// out of `quran_progress`, so the Quran total, history and statistics
  /// missed them. Copies them over; an existing higher value is kept.
  Future<void> _backfillQuranLog(DatabaseExecutor db) async {
    const wirdRecords =
        'SELECT r.id, r.date, r.current_value, r.target_value '
        'FROM daily_records r WHERE r.current_value > 0 AND r.worship_id = ('
        "SELECT id FROM worships WHERE seed_key = 'quran_wird' "
        "OR name = 'ورد القرآن' ORDER BY is_active DESC LIMIT 1)";
    await db.execute(
      'UPDATE quran_progress SET pages_read = MAX(pages_read, COALESCE('
      '(SELECT h.current_value FROM ($wirdRecords) h '
      'WHERE h.date = quran_progress.date), 0))',
    );
    await db.execute(
      'INSERT OR IGNORE INTO quran_progress(id, date, pages_read, daily_target) '
      'SELECT h.id, h.date, h.current_value, h.target_value '
      'FROM ($wirdRecords) h',
    );
  }

  Future<void> _onOpen(Database db) async {
    // Safety nets (all idempotent and non-destructive).
    await _createNotesTable(db);
    await _createSeedTables(db);
    await _syncAzkarIfChanged(db);
  }

  // ---------------------------------------------------------------------------
  // Schema helpers
  // ---------------------------------------------------------------------------

  Future<void> _createNotesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notes (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createSeedTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS deleted_seed_keys (
        seed_key TEXT PRIMARY KEY,
        deleted_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS seed_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createSeedKeyIndex(DatabaseExecutor db) async {
    // NULLs are allowed many times; a default key can exist only once.
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_worships_seed_key ON worships(seed_key)',
    );
  }

  // ---------------------------------------------------------------------------
  // Default worships
  // ---------------------------------------------------------------------------

  static List<DefaultWorshipSeed> get _defaultSeeds => [
    for (final w in AppConstants.defaultWorships)
      DefaultWorshipSeed(
        key: w['key'] as String,
        name: w['name'] as String,
        isRamadanOnly: false,
      ),
    for (final w in AppConstants.ramadanWorships)
      DefaultWorshipSeed(
        key: w['key'] as String,
        name: w['name'] as String,
        isRamadanOnly: true,
      ),
  ];

  /// v9 -> v10: add `seed_key`, backfill it by name for existing rows
  /// (preserving ids), merge the duplicated Ramadan 'القيام', and remember
  /// defaults that the user had already removed.
  ///
  /// Runs inside the onUpgrade transaction (do not open a nested one).
  Future<void> _migrateToSeedKeys(
    DatabaseExecutor txn, {
    bool markMissingAsDeleted = true,
  }) async {
    final columns = await txn.rawQuery('PRAGMA table_info(worships)');
    final hasSeedKey = columns.any((c) => c['name'] == 'seed_key');
    if (!hasSeedKey) {
      await txn.execute('ALTER TABLE worships ADD COLUMN seed_key TEXT');
    }
    await _createSeedTables(txn);

    final rows =
        (await txn.query(
              'worships',
              columns: [
                'id',
                'name',
                'is_ramadan_only',
                'seed_key',
                'sort_order',
              ],
            ))
            .map(
              (r) => ExistingWorshipRow(
                id: r['id'] as String,
                name: r['name'] as String,
                isRamadanOnly: (r['is_ramadan_only'] as int? ?? 0) == 1,
                seedKey: r['seed_key'] as String?,
                sortOrder: r['sort_order'] as int? ?? 0,
              ),
            )
            .toList();

    final assigned = WorshipSeedPlanner.backfillKeys(
      rows: rows,
      defaults: _defaultSeeds,
    );
    for (final entry in assigned.entries) {
      await txn.update(
        'worships',
        {'seed_key': entry.value},
        where: 'id = ?',
        whereArgs: [entry.key],
      );
    }

    // #27: 'القيام' used to be seeded twice (regular + Ramadan-only).
    // Merge the Ramadan copy's history into the regular one, then drop it.
    final qiyam = await txn.query(
      'worships',
      columns: ['id'],
      where: 'seed_key = ?',
      whereArgs: ['qiyam'],
    );
    if (qiyam.isNotEmpty) {
      final keepId = qiyam.first['id'] as String;
      final dups = await txn.query(
        'worships',
        columns: ['id'],
        where: "name = 'القيام' AND is_ramadan_only = 1 AND seed_key IS NULL",
      );
      for (final d in dups) {
        final dupId = d['id'] as String;
        await txn.rawUpdate(
          'UPDATE daily_records SET is_completed = 1, current_value = MAX(current_value, 1) '
          'WHERE worship_id = ? AND date IN '
          '(SELECT date FROM daily_records WHERE worship_id = ? AND is_completed = 1)',
          [keepId, dupId],
        );
        await txn.rawUpdate(
          'UPDATE OR IGNORE daily_records SET worship_id = ? WHERE worship_id = ?',
          [keepId, dupId],
        );
        await txn.delete(
          'daily_records',
          where: 'worship_id = ?',
          whereArgs: [dupId],
        );
        await txn.delete('worships', where: 'id = ?', whereArgs: [dupId]);
      }
    }

    // Defaults with no row at this point were removed by the user.
    final present = (await txn.rawQuery(
      'SELECT seed_key FROM worships WHERE seed_key IS NOT NULL',
    )).map((r) => r['seed_key'] as String).toSet();
    final missing = WorshipSeedPlanner.keysMissingAfterBackfill(
      defaultKeys: _defaultSeeds.map((d) => d.key).toList(),
      keysPresent: present,
    );
    final now = DateTime.now().toIso8601String();
    for (final key in markMissingAsDeleted ? missing : const <String>[]) {
      await txn.insert('deleted_seed_keys', {
        'seed_key': key,
        'deleted_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    await _createSeedKeyIndex(txn);
  }

  /// Inserts defaults whose key is neither present nor user-deleted.
  /// Called from onCreate/onUpgrade (already inside a transaction).
  Future<void> _insertMissingDefaultWorships(DatabaseExecutor txn) async {
    final existing = (await txn.rawQuery(
      'SELECT seed_key FROM worships WHERE seed_key IS NOT NULL',
    )).map((r) => r['seed_key'] as String).toSet();
    final deleted = (await txn.query(
      'deleted_seed_keys',
      columns: ['seed_key'],
    )).map((r) => r['seed_key'] as String).toSet();
    final toInsert = WorshipSeedPlanner.keysToInsert(
      defaultKeys: _defaultSeeds.map((d) => d.key).toList(),
      existingKeys: existing,
      deletedKeys: deleted,
    ).toSet();
    if (toInsert.isEmpty) return;

    final maxOrder =
        Sqflite.firstIntValue(
          await txn.rawQuery('SELECT MAX(sort_order) FROM worships'),
        ) ??
        -1;
    var nextOrder = maxOrder + 1;
    final now = DateTime.now().toIso8601String();

    Future<void> insertAll(
      List<Map<String, dynamic>> list,
      bool ramadanOnly,
    ) async {
      for (final w in list) {
        if (!toInsert.contains(w['key'])) continue;
        await txn.insert('worships', {
          'id': _uuid.v4(),
          'name': w['name'],
          'type': w['type'],
          'category': w['category'],
          'icon_name': w['icon'] ?? 'default',
          'target': w['target'],
          'is_active': 1,
          'is_ramadan_only': ramadanOnly ? 1 : 0,
          'sort_order': nextOrder++,
          'created_at': now,
          'seed_key': w['key'],
        });
      }
    }

    await insertAll(AppConstants.defaultWorships, false);
    await insertAll(AppConstants.ramadanWorships, true);
  }

  // ---------------------------------------------------------------------------
  // Azkar (bundled content)
  // ---------------------------------------------------------------------------

  static List<_AzkarCategorySeed> get _azkarSeeds => const [
    _AzkarCategorySeed(
      'sabah',
      'أذكار الصباح',
      'sunrise',
      AuthenticAzkarData.sabah,
    ),
    _AzkarCategorySeed(
      'masaa',
      'أذكار المساء',
      'sunset',
      AuthenticAzkarData.masaa,
    ),
    _AzkarCategorySeed('sleep', 'أذكار النوم', 'sleep', _sleepAzkar),
    _AzkarCategorySeed('wakeup', 'أذكار الاستيقاظ', 'wakeup', _wakeupAzkar),
    _AzkarCategorySeed(
      'after_prayer',
      'أذكار بعد الصلاة',
      'prayer',
      _afterPrayerAzkar,
    ),
    _AzkarCategorySeed('misc', 'أذكار متنوعة', 'misc', _miscAzkar),
    // أوراد أهل السنة والجماعة
    _AzkarCategorySeed(
      'ward_thanaa',
      'وِرْدُ الثناء والتمجيد',
      'hands',
      AwradAhlSunnahData.thanaa,
    ),
    _AzkarCategorySeed(
      'ward_salawat',
      'وِرْدُ الصلاة على النبي ﷺ',
      'heart',
      AwradAhlSunnahData.salawat,
    ),
    _AzkarCategorySeed(
      'ward_istighfar',
      'وِرْدُ الاستغفار',
      'dhikr',
      AwradAhlSunnahData.istighfar,
    ),
    _AzkarCategorySeed(
      'ward_sualat',
      'وِرْدُ السؤالات',
      'dua',
      AwradAhlSunnahData.sualat,
    ),
    _AzkarCategorySeed(
      'ward_istiaatha',
      'وِرْدُ الاستعاذات',
      'secret',
      AwradAhlSunnahData.istiaatha,
    ),
    _AzkarCategorySeed(
      'ward_ruqyah',
      'وِرْدُ الرقية الشرعية',
      'heart',
      AwradAhlSunnahData.ruqyah,
    ),
    _AzkarCategorySeed(
      'ward_karb',
      'وِرْدُ الكرب والهم',
      'dua',
      AwradAhlSunnahData.karb,
    ),
    _AzkarCategorySeed(
      'ward_sabah_masaa',
      'وِرْدُ الصباح والمساء',
      'morning',
      AwradAhlSunnahData.sabahMasaa,
    ),
  ];

  static String _azkarContentSignature() {
    return AzkarSeedIds.signature([
      for (final c in _azkarSeeds) ...[
        c.key,
        c.name,
        c.icon,
        for (final i in c.items) ...[
          '${i['text']}',
          '${i['count'] ?? 1}',
          '${i['source'] ?? ''}',
          '${i['virtue'] ?? ''}',
        ],
      ],
    ]);
  }

  Future<void> _syncAzkarIfChanged(Database db) async {
    final signature = _azkarContentSignature();
    final stored = await db.query(
      'seed_meta',
      where: 'key = ?',
      whereArgs: [_azkarSignatureKey],
    );
    if (stored.isNotEmpty && stored.first['value'] == signature) return;

    await db.transaction((txn) async {
      await _syncAzkar(txn);
      await txn.insert('seed_meta', {
        'key': _azkarSignatureKey,
        'value': signature,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  /// Upserts bundled azkar by deterministic id. Legacy random-id rows are
  /// mapped (category name + text) so their progress and counters move to the
  /// new ids; rows that are no longer bundled are removed (only content rows,
  /// never user tables).
  Future<void> _syncAzkar(Transaction txn) async {
    final seedItems = <(String, String, String)>[];
    for (final c in _azkarSeeds) {
      for (var i = 0; i < c.items.length; i++) {
        seedItems.add((
          AzkarSeedIds.itemId(c.key, i),
          c.name,
          c.items[i]['text'] as String,
        ));
      }
    }

    final legacyRows = await txn.rawQuery(
      'SELECT i.id AS id, i.text AS text, i.current_count AS current_count, '
      'c.name AS cat_name FROM azkar_items i '
      'LEFT JOIN azkar_categories c ON c.id = i.category_id',
    );
    final legacyMap = AzkarSeedIds.mapLegacyItems(
      legacyItems: [
        for (final r in legacyRows)
          (
            r['id'] as String,
            (r['cat_name'] as String?) ?? '',
            r['text'] as String,
          ),
      ],
      seedItems: seedItems,
    );
    final legacyCounts = {
      for (final r in legacyRows)
        r['id'] as String: r['current_count'] as int? ?? 0,
    };
    final newToOld = {for (final e in legacyMap.entries) e.value: e.key};

    final seedCategoryIds = <String>{};
    final seedItemIds = <String>{};
    for (final c in _azkarSeeds) {
      final catId = AzkarSeedIds.categoryId(c.key);
      seedCategoryIds.add(catId);
      await txn.insert('azkar_categories', {
        'id': catId,
        'name': c.name,
        'icon_name': c.icon,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.update(
        'azkar_categories',
        {'name': c.name, 'icon_name': c.icon},
        where: 'id = ?',
        whereArgs: [catId],
      );

      for (var i = 0; i < c.items.length; i++) {
        final item = c.items[i];
        final id = AzkarSeedIds.itemId(c.key, i);
        seedItemIds.add(id);
        final content = {
          'category_id': catId,
          'text': item['text'],
          'repetitions': item['count'] ?? 1,
          'source': item['source'],
          'virtue': item['virtue'],
        };
        final oldId = newToOld[id];
        await txn.insert('azkar_items', {
          'id': id,
          ...content,
          'current_count': oldId != null ? (legacyCounts[oldId] ?? 0) : 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.update(
          'azkar_items',
          content,
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }

    // Re-attach progress of legacy items to their deterministic ids.
    for (final e in legacyMap.entries) {
      await txn.rawUpdate(
        'UPDATE OR IGNORE azkar_progress SET azkar_item_id = ? WHERE azkar_item_id = ?',
        [e.value, e.key],
      );
    }

    // Remove content rows that are no longer bundled.
    for (final r in legacyRows) {
      final id = r['id'] as String;
      if (!seedItemIds.contains(id)) {
        await txn.delete('azkar_items', where: 'id = ?', whereArgs: [id]);
      }
    }
    final cats = await txn.query('azkar_categories', columns: ['id']);
    for (final r in cats) {
      final id = r['id'] as String;
      if (!seedCategoryIds.contains(id)) {
        await txn.delete('azkar_categories', where: 'id = ?', whereArgs: [id]);
      }
    }
  }

  Future<void> close() async {
    final pending = _database;
    if (pending == null) return;
    _database = null;
    await (await pending).close();
  }

  // Inline azkar content (normalized to text/count/source/virtue).
  static const List<Map<String, dynamic>> _sleepAzkar = [
    {
      'text': 'بِاسْمِكَ رَبِّـي وَضَعْـتُ جَنْـبي، وَبِكَ أَرْفَعُـه، فَإِن أَمْسَـكْتَ نَفْسـي فَارْحَمْـها، وَإِنْ أَرْسَلْتَـها فَاحْفَظْـها بِمـا تَحْفَـظُ بِـهِ عِبـادَكَ الصّـالِحـين.',
      'count': 1,
      'source': 'متفق عليه',
    },
    {
      'text': 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
      'count': 1,
      'source': 'البخاري',
    },
    {
      'text': 'اللَّهُمَّ قِنِي عَذَابَكَ يَوْمَ تَبْعَثُ عِبَادَكَ',
      'count': 3,
      'source': 'أبو داود والترمذي',
    },
    {'text': 'سُبْحَانَ اللَّهِ', 'count': 33, 'source': 'متفق عليه'},
    {'text': 'الْحَمْدُ لِلَّهِ', 'count': 33, 'source': 'متفق عليه'},
    {'text': 'اللَّهُ أَكْبَرُ', 'count': 34, 'source': 'متفق عليه'},
  ];

  static const List<Map<String, dynamic>> _wakeupAzkar = [
    {
      'text': 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
      'count': 1,
      'source': 'البخاري',
    },
    {
      'text': 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، سُبْحَانَ اللَّهِ وَالْحَمْدُ لِلَّهِ وَلَا إِلَهَ إِلَّا اللَّهُ وَاللَّهُ أَكْبَرُ وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ الْعَلِيِّ الْعَظِيمِ',
      'count': 1,
      'source': 'البخاري',
    },
  ];

  static const List<Map<String, dynamic>> _afterPrayerAzkar = [
    {
      'text':
          'أَسْتَغْفِرُ اللَّهَ، أَسْتَغْفِرُ اللَّهَ، أَسْتَغْفِرُ اللَّهَ',
      'count': 3,
      'source': 'مسلم',
    },
    {
      'text': 'اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ',
      'count': 1,
      'source': 'مسلم',
    },
    {
      'text': 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، اللَّهُمَّ لَا مَانِعَ لِمَا أَعْطَيْتَ وَلَا مُعْطِيَ لِمَا مَنَعْتَ وَلَا يَنْفَعُ ذَا الْجَدِّ مِنْكَ الْجَدُّ',
      'count': 1,
      'source': 'متفق عليه',
    },
    {'text': 'سُبْحَانَ اللَّهِ', 'count': 33, 'source': 'مسلم'},
    {'text': 'الْحَمْدُ لِلَّهِ', 'count': 33, 'source': 'مسلم'},
    {'text': 'اللَّهُ أَكْبَرُ', 'count': 33, 'source': 'مسلم'},
    {
      'text': 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
      'count': 1,
      'source': 'مسلم',
      'virtue': 'تمام المائة بعد التسبيح والتحميد والتكبير',
    },
    {
      'text': 'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ، وَشُكْرِكَ، وَحُسْنِ عِبَادَتِكَ',
      'count': 1,
      'source': 'أبو داود والنسائي',
    },
  ];

  static const List<Map<String, dynamic>> _miscAzkar = [
    {
      'text': 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      'count': 10,
      'source': 'متفق عليه',
      'virtue': 'كنز من كنوز الجنة',
    },
    {
      'text': 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      'count': 10,
      'source': 'متفق عليه',
      'virtue':
          'كلمتان خفيفتان على اللسان ثقيلتان في الميزان حبيبتان إلى الرحمن',
    },
    {
      'text': 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      'count': 10,
      'source': 'مسلم',
    },
    {
      'text': 'رَبِّ اغْفِرْ لِي وَتُبْ عَلَيَّ إِنَّكَ أَنْتَ التَّوَّابُ الْغَفُورُ',
      'count': 100,
      'source': 'أبو داود والترمذي',
    },
    {
      'text': 'لَا إِلَهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ',
      'count': 10,
      'source': 'الأنبياء 87',
      'virtue': 'دعوة ذي النون لم يدع بها مسلم قط إلا استجاب الله له',
    },
  ];
}
