/// Pure (DB-free) planning logic for seeding default worships.
///
/// Rules:
/// * Defaults are identified by a stable `seed_key`, never by their name.
/// * A default is inserted only when no row carries its key AND the user has
///   not deleted it before (deleted keys are remembered).
/// * Upgrading from a schema without `seed_key` backfills keys by name, so the
///   existing rows (and their ids / daily_records) are preserved.
library;

class DefaultWorshipSeed {
  final String key;
  final String name;
  final bool isRamadanOnly;

  const DefaultWorshipSeed({
    required this.key,
    required this.name,
    required this.isRamadanOnly,
  });
}

/// Minimal view of an existing `worships` row used by the planner.
class ExistingWorshipRow {
  final String id;
  final String name;
  final bool isRamadanOnly;
  final String? seedKey;
  final int sortOrder;

  const ExistingWorshipRow({
    required this.id,
    required this.name,
    required this.isRamadanOnly,
    required this.seedKey,
    this.sortOrder = 0,
  });
}

class WorshipSeedPlanner {
  WorshipSeedPlanner._();

  /// Keys of defaults that must be inserted now.
  static List<String> keysToInsert({
    required List<String> defaultKeys,
    required Set<String> existingKeys,
    required Set<String> deletedKeys,
  }) {
    return [
      for (final k in defaultKeys)
        if (!existingKeys.contains(k) && !deletedKeys.contains(k)) k,
    ];
  }

  /// Assigns seed keys to legacy rows (seed_key IS NULL) by exact name and
  /// Ramadan flag. Each key is given to at most one row (the lowest
  /// sort_order), and keys already present in the table are skipped.
  /// Returns a map of row id -> seed key.
  static Map<String, String> backfillKeys({
    required List<ExistingWorshipRow> rows,
    required List<DefaultWorshipSeed> defaults,
  }) {
    final taken = rows.map((r) => r.seedKey).whereType<String>().toSet();
    final candidates = rows.where((r) => r.seedKey == null).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final assigned = <String, String>{};
    for (final d in defaults) {
      if (taken.contains(d.key)) continue;
      for (final r in candidates) {
        if (assigned.containsKey(r.id)) continue;
        if (r.name.trim() == d.name && r.isRamadanOnly == d.isRamadanOnly) {
          assigned[r.id] = d.key;
          taken.add(d.key);
          break;
        }
      }
    }
    return assigned;
  }

  /// When migrating a legacy DB, a default that has no row at all must have
  /// been deleted by the user: remember it so it is never re-added.
  static Set<String> keysMissingAfterBackfill({
    required List<String> defaultKeys,
    required Set<String> keysPresent,
  }) {
    return defaultKeys.where((k) => !keysPresent.contains(k)).toSet();
  }
}

/// Deterministic ids for the bundled azkar so that `azkar_progress` rows stay
/// attached to their items across content updates.
class AzkarSeedIds {
  AzkarSeedIds._();

  static String categoryId(String categoryKey) => 'azkar_cat_$categoryKey';

  static String itemId(String categoryKey, int index) =>
      'azkar_${categoryKey}_$index';

  /// Maps legacy (random-UUID) azkar item ids to new deterministic ids by
  /// matching category name + text. Duplicated texts inside one category are
  /// matched in order.
  ///
  /// [legacyItems]: (id, categoryName, text) of existing rows.
  /// [seedItems]: (id, categoryName, text) of the bundled content.
  static Map<String, String> mapLegacyItems({
    required List<(String id, String categoryName, String text)> legacyItems,
    required List<(String id, String categoryName, String text)> seedItems,
  }) {
    final seedIds = seedItems.map((e) => e.$1).toSet();
    final queues = <String, List<String>>{};
    for (final s in seedItems) {
      queues.putIfAbsent('${s.$2}\u0000${s.$3}', () => []).add(s.$1);
    }
    final result = <String, String>{};
    for (final l in legacyItems) {
      if (seedIds.contains(l.$1)) continue; // already deterministic
      final q = queues['${l.$2}\u0000${l.$3}'];
      if (q == null || q.isEmpty) continue;
      result[l.$1] = q.removeAt(0);
    }
    return result;
  }

  /// Stable 32-bit FNV-1a hash (Dart's String.hashCode is not guaranteed to be
  /// stable across runs/versions).
  static String signature(Iterable<String> parts) {
    var hash = 0x811c9dc5;
    for (final p in parts) {
      for (final unit in p.codeUnits) {
        hash ^= unit;
        hash = (hash * 0x01000193) & 0xffffffff;
      }
      hash ^= 0x1f;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16);
  }
}
