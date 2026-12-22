import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:islamic_daily_tracker/features/radio/data/radio_repository.dart';
import 'package:islamic_daily_tracker/features/radio/data/radio_station.dart';
import 'package:islamic_daily_tracker/features/radio/providers/radio_providers.dart';

class _MemStore implements RadioKeyValueStore {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

const _bundled = '''
[
 {"name": "تراتيل قصيرة متميزة", "name_en": "Amazing short Recitations", "url": "https://qurango.net/radio/tarateel", "category": "others"},
 {"name": "ترجمة معاني القرآن باللغة الفرنسية", "name_en": "French", "url": "https://qurango.net/radio/french ", "category": "translation"},
 {"name": "إذاعة القرآن الكريم - السعودية", "name_en": "Saudi", "url": "https://stream.radiojar.com/0tpy1h0kxtzuv", "category": "others"},
 {"name": "الحرم المكي", "name_en": "Makkah", "url": "https://r7.tarat.com:8004/;", "category": "others"},
 {"name": "", "url": "https://qurango.net/radio/empty", "category": "quran"}
]
''';

String _api(List<Map<String, Object>> radios) => jsonEncode({'radios': radios});

final _apiBody = _api([
  {
    'id': 1,
    'name': 'تراتيل',
    'url': 'https://backup.qurango.net/radio/tarateel',
    'recent_date': '2020-04-25',
  },
  {
    'id': 2,
    'name': 'ترجمة فرنسية',
    'url': 'https://backup.qurango.net/radio/french',
    'recent_date': '2020-04-25',
  },
  {
    'id': 3,
    'name': 'نورين محمد صديق',
    'url': 'https://backup.qurango.net/radio/nourin_siddig',
    'recent_date': '2020-04-25',
  },
  {
    'id': 4,
    'name': 'المختصر في تفسير القرآن الكريم باللغة الفلبينية',
    'url': 'https://backup.qurango.net/radio/mokhtasr-filipino',
    'recent_date': '2020-04-25',
  },
  {
    'id': 5,
    'name': 'إذاعة السعودية',
    'url': 'https://stream.radiojar.com/0tpy1h0kxtzuv',
    'recent_date': '2020-04-25',
  },
]);

RadioRepository _repo(
  http.Client client,
  _MemStore store, {
  String bundled = _bundled,
}) => RadioRepository(
  client: client,
  store: store,
  loadBundled: () async => bundled,
);

void main() {
  test('parseBundled trims urls, skips invalid entries and dedupes', () {
    final list = RadioRepository.parseBundled(_bundled);
    expect(list, hasLength(4));
    expect(list[1].url, 'https://qurango.net/radio/french');
    expect(list[1].category, 'translation');
    expect(list[0].nameEn, 'Amazing short Recitations');
  });

  test('parseApi reads the v3 shape and enriches from the bundled list', () {
    final bundled = RadioRepository.parseBundled(_bundled);
    final list = RadioRepository.parseApi(_apiBody, bundled);
    expect(list, hasLength(5));
    final tarateel = list.first;
    expect(tarateel.url, 'https://backup.qurango.net/radio/tarateel');
    expect(tarateel.name, 'تراتيل قصيرة متميزة', reason: 'bundled name wins');
    expect(tarateel.category, 'others');
    expect(
      list[2].category,
      'quran',
      reason: 'unknown reciter guessed as quran',
    );
    expect(list[3].category, 'translation');
  });

  test('keyForUrl matches backup/main hosts and trailing slash/semicolon', () {
    expect(
      RadioStation.keyForUrl('https://backup.qurango.net/radio/x'),
      RadioStation.keyForUrl('http://qurango.net/radio/x/ '),
    );
    expect(
      RadioStation.keyForUrl('https://r7.tarat.com:8004/;'),
      'r7.tarat.com:8004',
    );
  });

  test(
    'merge pins featured on top, removes duplicates of featured streams',
    () {
      final bundled = RadioRepository.parseBundled(_bundled);
      final remote = RadioRepository.parseApi(_apiBody, bundled);
      final merged = RadioRepository.merge(remote: remote, bundled: bundled);
      expect(merged.take(3).map((s) => s.id), ['cairo', 'saudi', 'sunnah']);
      // Saudi radiojar stream appears once (as featured).
      expect(
        merged.where((s) => s.url.contains('0tpy1h0kxtzuv')),
        hasLength(1),
      );
      // Bundled-only station (Makkah) is kept, remote duplicates are not repeated.
      expect(merged.where((s) => s.name == 'الحرم المكي'), hasLength(1));
      expect(
        merged.where((s) => s.id.endsWith('radio/tarateel')),
        hasLength(1),
      );
      expect(merged, hasLength(3 + 4 + 1));
    },
  );

  test(
    'fetchRemote caches the good response; later failures use the cache',
    () async {
      final store = _MemStore();
      var calls = 0;
      final ok = MockClient((req) async {
        calls++;
        expect(req.url.toString(), contains('api/v3/radios'));
        return http.Response.bytes(utf8.encode(_apiBody), 200);
      });
      final remote = await _repo(ok, store).load();
      expect(calls, 1);
      expect(remote.source, RadioCatalogSource.remote);
      expect(store.data[RadioRepository.cacheKey], isNotNull);

      final failing = MockClient(
        (_) async => throw const SocketException('offline'),
      );
      final cached = await _repo(failing, store).load();
      expect(cached.source, RadioCatalogSource.cache);
      expect(cached.stations.map((s) => s.name), contains('نورين محمد صديق'));
    },
  );

  test('falls back to the bundled asset when offline with no cache', () async {
    final failing = MockClient((_) async => http.Response('oops', 500));
    final catalog = await _repo(failing, _MemStore()).load();
    expect(catalog.source, RadioCatalogSource.bundled);
    expect(catalog.stations.first.id, 'cairo');
    expect(catalog.stations, hasLength(3 + 3));
  });

  test('bad JSON from the API is ignored', () async {
    final store = _MemStore();
    final bad = MockClient((_) async => http.Response('<html>', 200));
    final catalog = await _repo(bad, store).load();
    expect(catalog.source, RadioCatalogSource.bundled);
    expect(store.data, isEmpty);
  });

  test('favorites persist', () async {
    final store = _MemStore();
    final repo = _repo(MockClient((_) async => http.Response('', 500)), store);
    await repo.saveFavorites({'cairo', 'qurango.net/radio/tarateel'});
    expect(await repo.loadFavorites(), {'cairo', 'qurango.net/radio/tarateel'});
  });

  test(
    'filterStations: favorites first, chips and Arabic-insensitive search',
    () {
      final bundled = RadioRepository.parseBundled(_bundled);
      final all = RadioRepository.merge(bundled: bundled);
      final favs = {'qurango.net/radio/french'};
      final list = filterStations(
        all,
        group: RadioCategoryGroup.all,
        query: '',
        favorites: favs,
      );
      expect(list.first.id, 'qurango.net/radio/french');
      expect(list[1].id, 'cairo');

      final translations = filterStations(
        all,
        group: RadioCategoryGroup.groups.firstWhere(
          (g) => g.id == 'translation',
        ),
        query: '',
        favorites: const {},
      );
      expect(translations.single.category, 'translation');

      final search = filterStations(
        all,
        group: RadioCategoryGroup.all,
        query: 'الحرم',
        favorites: const {},
      );
      expect(search.single.name, 'الحرم المكي');
      final alef = filterStations(
        all,
        group: RadioCategoryGroup.all,
        query: 'اذاعة',
        favorites: const {},
      );
      expect(alef.length, greaterThanOrEqualTo(3));

      final onlyFavs = filterStations(
        all,
        group: RadioCategoryGroup.favorites,
        query: '',
        favorites: favs,
      );
      expect(onlyFavs.single.id, 'qurango.net/radio/french');
    },
  );

  test('bundled asset is valid and large', () {
    final body = File('assets/data/radio_stations.json').readAsStringSync();
    final list = RadioRepository.parseBundled(body);
    expect(list.length, 175);
    final merged = RadioRepository.merge(bundled: list);
    expect(merged.length, 177, reason: '175 + 3 featured − 1 duplicate');
    expect(merged.where((s) => s.category == 'quran').length, greaterThan(100));
  });
}
