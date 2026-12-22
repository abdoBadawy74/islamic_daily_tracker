import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/features/radio/data/radio_repository.dart';
import 'package:islamic_daily_tracker/features/radio/data/radio_station.dart';

/// Stores radio values in the app's key-value `app_settings` table.
class AppSettingsRadioStore implements RadioKeyValueStore {
  AppSettingsRadioStore(this._db);
  final DatabaseHelper _db;

  @override
  Future<String?> read(String key) async {
    final db = await _db.database;
    final rows = await db.rawQuery(
      'SELECT value FROM app_settings WHERE key = ? LIMIT 1',
      [key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  @override
  Future<void> write(String key, String value) async {
    final db = await _db.database;
    await db.rawInsert(
      'INSERT OR REPLACE INTO app_settings(key, value) VALUES(?, ?)',
      [key, value],
    );
  }
}

const radioStationsAsset = 'assets/data/radio_stations.json';

final radioRepositoryProvider = Provider<RadioRepository>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return RadioRepository(
    client: client,
    store: AppSettingsRadioStore(ref.watch(databaseHelperProvider)),
    loadBundled: () => rootBundle.loadString(radioStationsAsset),
  );
});

/// Station list: shows the local (cached or bundled) list immediately, then
/// refreshes from the network in the background.
class RadioCatalogNotifier extends AsyncNotifier<RadioCatalog> {
  bool _refreshing = false;

  @override
  Future<RadioCatalog> build() async {
    final repo = ref.watch(radioRepositoryProvider);
    final local = await repo.loadLocal();
    unawaited(Future.microtask(refresh));
    return local;
  }

  /// Returns true if the live list was fetched.
  Future<bool> refresh() async {
    if (_refreshing) return false;
    _refreshing = true;
    try {
      final remote = await ref.read(radioRepositoryProvider).fetchRemote();
      if (remote != null) state = AsyncData(remote);
      return remote != null;
    } finally {
      _refreshing = false;
    }
  }
}

final radioCatalogProvider =
    AsyncNotifierProvider<RadioCatalogNotifier, RadioCatalog>(
      RadioCatalogNotifier.new,
    );

/// Favorite station ids, persisted.
class RadioFavoritesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final repo = ref.watch(radioRepositoryProvider);
    repo.loadFavorites().then((ids) {
      if (ids.isNotEmpty) state = {...ids, ...state};
    });
    return <String>{};
  }

  Future<void> toggle(String id) async {
    final next = {...state};
    if (!next.remove(id)) next.add(id);
    state = next;
    await ref.read(radioRepositoryProvider).saveFavorites(next);
  }
}

final radioFavoritesProvider =
    NotifierProvider<RadioFavoritesNotifier, Set<String>>(
      RadioFavoritesNotifier.new,
    );

/// Filters [stations] by chip group and search text. Favorites come first
/// (in list order), featured stations stay pinned above the rest.
List<RadioStation> filterStations(
  List<RadioStation> stations, {
  required RadioCategoryGroup group,
  required String query,
  required Set<String> favorites,
}) {
  final q = normalizeArabic(query.trim());
  bool matchesQuery(RadioStation s) {
    if (q.isEmpty) return true;
    return normalizeArabic(s.name).contains(q) ||
        s.nameEn.toLowerCase().contains(q.toLowerCase());
  }

  final filtered = stations
      .where((s) => group.matches(s, favorites) && matchesQuery(s))
      .toList();
  final favs = filtered.where((s) => favorites.contains(s.id));
  final featured = filtered.where(
    (s) => s.featured && !favorites.contains(s.id),
  );
  final rest = filtered.where((s) => !s.featured && !favorites.contains(s.id));
  return [...favs, ...featured, ...rest];
}

/// Loose Arabic matching: ignores diacritics and alef/yaa/taa-marbuta forms.
String normalizeArabic(String s) {
  return s
      .replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');
}
