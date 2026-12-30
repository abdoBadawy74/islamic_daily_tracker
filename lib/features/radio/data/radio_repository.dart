import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:islamic_daily_tracker/features/radio/data/radio_station.dart';

/// Minimal key-value persistence used by the radio feature.
abstract class RadioKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

/// Where the current list came from.
enum RadioCatalogSource { remote, cache, bundled }

class RadioCatalog {
  const RadioCatalog(this.stations, this.source);

  /// Featured stations first, then the rest (deduplicated).
  final List<RadioStation> stations;
  final RadioCatalogSource source;
}

/// Loads the radio station list:
/// live mp3quran.net API → last good response (cached) → bundled asset.
/// The three featured stations are always pinned at the top.
class RadioRepository {
  RadioRepository({
    required this.client,
    required this.store,
    required this.loadBundled,
    Uri? endpoint,
    this.timeout = const Duration(seconds: 10),
  }) : endpoint = endpoint ?? defaultEndpoint;

  static final defaultEndpoint = Uri.parse(
    'https://mp3quran.net/api/v3/radios?language=ar',
  );
  static const cacheKey = 'radio_api_cache_v1';
  static const favoritesKey = 'radio_favorites_v1';

  final http.Client client;
  final RadioKeyValueStore store;
  final Future<String> Function() loadBundled;
  final Uri endpoint;
  final Duration timeout;

  static const featured = <RadioStation>[
    RadioStation(
      id: 'cairo',
      name: 'إذاعة القرآن الكريم — القاهرة',
      subtitle: 'البث المباشر من القاهرة',
      url: 'https://n12.radiojar.com/8s5u5tpdtwzuv',
      category: 'featured',
      featured: true,
    ),
    RadioStation(
      id: 'saudi',
      name: 'إذاعة القرآن الكريم — السعودية',
      subtitle: 'البث المباشر من المملكة العربية السعودية',
      url: 'https://stream.radiojar.com/0tpy1h0kxtzuv',
      category: 'featured',
      featured: true,
    ),
    RadioStation(
      id: 'sunnah',
      name: 'إذاعة السنة النبوية — السعودية',
      subtitle: 'البث المباشر من المسجد النبوي الشريف',
      url: 'https://cdn-globecast.akamaized.net/live/eds/saudi_sunnah/hls_roku/index.m3u8',
      category: 'featured',
      featured: true,
    ),
  ];

  List<RadioStation>? _bundledCache;

  Future<List<RadioStation>> _bundled() async {
    if (_bundledCache != null) return _bundledCache!;
    try {
      return _bundledCache = parseBundled(await loadBundled());
    } catch (_) {
      return _bundledCache = const [];
    }
  }

  /// Fast local list for the first paint: cached API response if any,
  /// otherwise the bundled asset.
  Future<RadioCatalog> loadLocal() async {
    final bundled = await _bundled();
    try {
      final cached = await store.read(cacheKey);
      if (cached != null && cached.isNotEmpty) {
        final remote = parseApi(cached, bundled);
        if (remote.isNotEmpty) {
          return RadioCatalog(
            merge(remote: remote, bundled: bundled),
            RadioCatalogSource.cache,
          );
        }
      }
    } catch (_) {
      // Corrupt cache: fall through to the bundled list.
    }
    return RadioCatalog(merge(bundled: bundled), RadioCatalogSource.bundled);
  }

  /// Fetches the live list. On success the raw response is cached and the
  /// merged list returned; on any failure returns null.
  Future<RadioCatalog?> fetchRemote() async {
    final bundled = await _bundled();
    try {
      final resp = await client.get(endpoint).timeout(timeout);
      if (resp.statusCode != 200) return null;
      final body = utf8.decode(resp.bodyBytes);
      final remote = parseApi(body, bundled);
      if (remote.isEmpty) return null;
      await store.write(cacheKey, body);
      return RadioCatalog(
        merge(remote: remote, bundled: bundled),
        RadioCatalogSource.remote,
      );
    } catch (_) {
      return null;
    }
  }

  /// Remote, else cache, else bundled.
  Future<RadioCatalog> load() async => await fetchRemote() ?? await loadLocal();

  Future<Set<String>> loadFavorites() async {
    try {
      final raw = await store.read(favoritesKey);
      if (raw == null || raw.isEmpty) return <String>{};
      return (jsonDecode(raw) as List).map((e) => e.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> saveFavorites(Set<String> ids) =>
      store.write(favoritesKey, jsonEncode(ids.toList()));

  // ------------------------------------------------------------- parsing

  /// Parses the bundled asset: a JSON list of
  /// `{name, name_en, url, category}`.
  static List<RadioStation> parseBundled(String body) {
    final decoded = jsonDecode(body);
    final list = decoded is Map
        ? decoded['radios'] ?? decoded['stations']
        : decoded;
    if (list is! List) return const [];
    final out = <RadioStation>[];
    final seen = <String>{};
    for (final e in list) {
      if (e is! Map) continue;
      final url = (e['url'] ?? '').toString().trim();
      final name = (e['name'] ?? '').toString().trim();
      if (url.isEmpty || name.isEmpty || !url.startsWith('http')) continue;
      final key = RadioStation.keyForUrl(url);
      if (!seen.add(key)) continue;
      final cat = (e['category'] ?? '').toString().trim();
      out.add(
        RadioStation(
          id: key,
          name: name,
          nameEn: (e['name_en'] ?? '').toString().trim(),
          url: url,
          category: cat.isEmpty ? guessCategory(name) : cat,
        ),
      );
    }
    return out;
  }

  /// Parses the mp3quran v3 API response:
  /// `{"radios": [{"id": 1, "name": "...", "url": "...", "recent_date": "..."}]}`.
  /// The API has no categories, so they (and English names) are taken from
  /// the bundled list by URL, or guessed from the Arabic name.
  static List<RadioStation> parseApi(String body, List<RadioStation> bundled) {
    final decoded = jsonDecode(body);
    final list = decoded is Map ? decoded['radios'] : decoded;
    if (list is! List) return const [];
    final byKey = {for (final s in bundled) s.id: s};
    final out = <RadioStation>[];
    final seen = <String>{};
    for (final e in list) {
      if (e is! Map) continue;
      final url = (e['url'] ?? '').toString().trim();
      final apiName = (e['name'] ?? '').toString().trim();
      if (url.isEmpty || apiName.isEmpty || !url.startsWith('http')) continue;
      final key = RadioStation.keyForUrl(url);
      if (!seen.add(key)) continue;
      final known = byKey[key];
      out.add(
        RadioStation(
          id: key,
          // The bundled names are more descriptive (e.g. include the riwaya).
          name: known?.name ?? apiName,
          nameEn: known?.nameEn ?? '',
          url: url,
          category: known?.category ?? guessCategory(apiName),
        ),
      );
    }
    return out;
  }

  static String guessCategory(String name) {
    // Any other-language programme (incl. translated tafseer).
    if (name.contains('ترجمة') || name.contains('باللغة')) {
      return 'translation';
    }
    if (name.contains('تفسير')) return 'tafseer';
    if (name.contains('السيرة') || name.contains('الشمائل')) {
      return 'biography_of_the_prophet';
    }
    if (name.contains('أذكار') || name.contains('اذكار')) return 'adhkar';
    if (name.contains('رقية') || name.contains('الرقية')) return 'roqyah';
    if (name.contains('فتاوى') || name.contains('الفتاوى')) return 'fatwas';
    return 'quran';
  }

  /// Curated reciter keywords (all translations and fatwas are excluded too).
  static const List<String> allowedReciterKeywords = [
    'سعد الغامدي',
    'سعود الشريم',
    'عبدالباسط عبدالصمد',
    'ماهر المعيقلي',
    'محمد أيوب',
    'محمد صديق المنشاوي',
    'محمد جبريل',
    'محمود خليل الحصري',
    'محمود علي البنا',
    'مشاري العفاسي',
    'مشاري راشد العفاسي',
    'أحمد عامر',
    'خالد الجليل',
    'عبدالله الموسى',
    'عبدالله موسى',
    'ماجد الزامل',
    'بندر بليله',
    'بندر بليلة',
    'أحمد طالب',
    'هزاع البلوشي',
    'إدريس أبكر',
    'خالد القحطاني',
    'صلاح البدير',
    'صالح البدير',
    'صلاح بو خاطر',
    'عادل ريان',
    'عبدالبارئ الثبيتي',
    'عبدالباري الثبيتي',
  ];

  static bool isStationAllowed(RadioStation s) {
    if (s.category == 'translation' || s.category == 'fatwas') return false;
    final lowerName = s.name.toLowerCase();
    if (lowerName.contains('ترجمة') ||
        lowerName.contains('باللغة') ||
        lowerName.contains('الفتاوى') ||
        lowerName.contains('فتاوى')) {
      return false;
    }
    if (s.category == 'quran') {
      final compact = s.name.replaceAll(' ', '');
      return allowedReciterKeywords.any(
        (k) => compact.contains(k.replaceAll(' ', '')),
      );
    }
    return true;
  }

  /// Featured first, then [remote] (if any), then bundled-only stations,
  /// without duplicates (by stream URL), filtered to allowed stations.
  static List<RadioStation> merge({
    List<RadioStation> remote = const [],
    List<RadioStation> bundled = const [],
  }) {
    final seen = <String>{
      for (final f in featured) RadioStation.keyForUrl(f.url),
    };
    final rest = <RadioStation>[];
    for (final s in [...remote, ...bundled]) {
      if (!isStationAllowed(s)) continue;
      if (seen.add(RadioStation.keyForUrl(s.url))) rest.add(s);
    }
    return [...featured, ...rest];
  }
}
