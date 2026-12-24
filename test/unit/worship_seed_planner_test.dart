import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/data/datasources/local/worship_seed_planner.dart';

void main() {
  group('WorshipSeedPlanner.keysToInsert', () {
    test('fresh install inserts every default', () {
      final keys = ['a', 'b', 'c'];
      expect(
        WorshipSeedPlanner.keysToInsert(
          defaultKeys: keys,
          existingKeys: {},
          deletedKeys: {},
        ),
        keys,
      );
    });

    test('never re-adds existing or user-deleted defaults', () {
      expect(
        WorshipSeedPlanner.keysToInsert(
          defaultKeys: ['a', 'b', 'c', 'new'],
          existingKeys: {'a', 'c'},
          deletedKeys: {'b'},
        ),
        ['new'],
      );
    });
  });

  group('WorshipSeedPlanner.backfillKeys (v9 -> v10)', () {
    const defaults = [
      DefaultWorshipSeed(key: 'qiyam', name: 'القيام', isRamadanOnly: false),
      DefaultWorshipSeed(key: 'witr', name: 'الوتر', isRamadanOnly: false),
      DefaultWorshipSeed(
        key: 'ramadan_fasting',
        name: 'الصيام',
        isRamadanOnly: true,
      ),
    ];

    test('keeps existing ids and matches by name + Ramadan flag', () {
      final result = WorshipSeedPlanner.backfillKeys(
        rows: const [
          ExistingWorshipRow(
            id: 'u1',
            name: 'القيام',
            isRamadanOnly: false,
            seedKey: null,
            sortOrder: 5,
          ),
          ExistingWorshipRow(
            id: 'u2',
            name: 'القيام',
            isRamadanOnly: true,
            seedKey: null,
            sortOrder: 30,
          ),
          ExistingWorshipRow(
            id: 'u3',
            name: 'الصيام',
            isRamadanOnly: true,
            seedKey: null,
          ),
          ExistingWorshipRow(
            id: 'custom',
            name: 'ورد خاص',
            isRamadanOnly: false,
            seedKey: null,
          ),
        ],
        defaults: defaults,
      );
      expect(result, {'u1': 'qiyam', 'u3': 'ramadan_fasting'});
    });

    test('a renamed/deleted default is reported missing, not re-inserted', () {
      final assigned = WorshipSeedPlanner.backfillKeys(
        rows: const [
          ExistingWorshipRow(
            id: 'u1',
            name: 'القيام',
            isRamadanOnly: false,
            seedKey: null,
          ),
        ],
        defaults: defaults,
      );
      final missing = WorshipSeedPlanner.keysMissingAfterBackfill(
        defaultKeys: defaults.map((d) => d.key).toList(),
        keysPresent: assigned.values.toSet(),
      );
      expect(missing, {'witr', 'ramadan_fasting'});
      // ...and once remembered as deleted, they are never inserted again.
      expect(
        WorshipSeedPlanner.keysToInsert(
          defaultKeys: defaults.map((d) => d.key).toList(),
          existingKeys: assigned.values.toSet(),
          deletedKeys: missing,
        ),
        isEmpty,
      );
    });

    test('a key already present is not assigned twice', () {
      final result = WorshipSeedPlanner.backfillKeys(
        rows: const [
          ExistingWorshipRow(
            id: 'a',
            name: 'الوتر',
            isRamadanOnly: false,
            seedKey: 'witr',
          ),
          ExistingWorshipRow(
            id: 'b',
            name: 'الوتر',
            isRamadanOnly: false,
            seedKey: null,
          ),
        ],
        defaults: defaults,
      );
      expect(result.containsKey('b'), isFalse);
    });
  });

  group('AppConstants seed data', () {
    test('seed keys are unique and present', () {
      final all = [
        ...AppConstants.defaultWorships,
        ...AppConstants.ramadanWorships,
      ];
      final keys = all.map((w) => w['key']).toList();
      expect(keys.every((k) => k is String && k.isNotEmpty), isTrue);
      expect(keys.toSet().length, keys.length);
    });

    test("'القيام' is seeded only once (#27)", () {
      final all = [
        ...AppConstants.defaultWorships,
        ...AppConstants.ramadanWorships,
      ];
      expect(all.where((w) => w['name'] == 'القيام').length, 1);
    });
  });

  group('AzkarSeedIds', () {
    test('ids are deterministic', () {
      expect(AzkarSeedIds.itemId('sabah', 3), AzkarSeedIds.itemId('sabah', 3));
      expect(AzkarSeedIds.categoryId('sabah'), 'azkar_cat_sabah');
    });

    test('maps legacy random ids by category + text (duplicates in order)', () {
      final map = AzkarSeedIds.mapLegacyItems(
        legacyItems: const [
          ('old1', 'أذكار النوم', 'سبحان الله'),
          ('old2', 'أذكار بعد الصلاة', 'سبحان الله'),
          ('old3', 'أذكار النوم', 'نص محذوف'),
          ('azkar_sleep_0', 'أذكار النوم', 'سبحان الله'),
        ],
        seedItems: const [
          ('azkar_sleep_0', 'أذكار النوم', 'سبحان الله'),
          ('azkar_after_prayer_3', 'أذكار بعد الصلاة', 'سبحان الله'),
        ],
      );
      expect(map, {'old1': 'azkar_sleep_0', 'old2': 'azkar_after_prayer_3'});
    });

    test('signature is stable and content-sensitive', () {
      final a = AzkarSeedIds.signature(['x', 'y']);
      expect(AzkarSeedIds.signature(['x', 'y']), a);
      expect(AzkarSeedIds.signature(['xy']), isNot(a));
      expect(AzkarSeedIds.signature(['x', 'z']), isNot(a));
    });
  });
}
