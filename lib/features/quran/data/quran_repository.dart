import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:islamic_daily_tracker/features/quran/data/arabic_search_normalizer.dart';

class AyahModel {
  final int number; // Global number 1..6236
  final String text; // Raw Uthmani text
  final int numberInSurah;
  final int juz;
  final int manzil;
  final int page;
  final int ruku;
  final int hizbQuarter;
  final bool sajda;

  const AyahModel({
    required this.number,
    required this.text,
    required this.numberInSurah,
    required this.juz,
    required this.manzil,
    required this.page,
    required this.ruku,
    required this.hizbQuarter,
    required this.sajda,
  });

  factory AyahModel.fromJson(Map<String, dynamic> json) {
    final sajdaVal = json['sajda'];
    final bool hasSajda = (sajdaVal is bool)
        ? sajdaVal
        : (sajdaVal != null && sajdaVal != false);

    return AyahModel(
      number: json['number'] as int,
      text: (json['text'] as String).replaceAll('\uFEFF', '').trim(),
      numberInSurah: json['numberInSurah'] as int,
      juz: json['juz'] as int? ?? 1,
      manzil: json['manzil'] as int? ?? 1,
      page: json['page'] as int? ?? 1,
      ruku: json['ruku'] as int? ?? 1,
      hizbQuarter: json['hizbQuarter'] as int? ?? 1,
      sajda: hasSajda,
    );
  }

  /// Clean Uthmani text:
  /// For Surahs 2-114, ayah 1 usually includes the Basmala prefix in api.alquran.cloud.
  /// We strip it so the Basmala banner appears at the top cleanly and isn't repeated.
  String getUthmaniTextForSurah(int surahNumber) {
    if (surahNumber == 1 || surahNumber == 9) return text;
    const basmala1 = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
    const basmala2 = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ';
    if (numberInSurah == 1) {
      if (text.startsWith(basmala2)) {
        return text.substring(basmala2.length).trim();
      } else if (text.startsWith(basmala1)) {
        return text.substring(basmala1.length).trim();
      }
    }
    return text;
  }
}

class SurahFullModel {
  final int number;
  final String nameArabic;
  final String englishName;
  final String revelationType;
  final List<AyahModel> ayahs;

  const SurahFullModel({
    required this.number,
    required this.nameArabic,
    required this.englishName,
    required this.revelationType,
    required this.ayahs,
  });

  Map<int, List<AyahModel>> get ayahsByPage {
    final Map<int, List<AyahModel>> pages = {};
    for (final ayah in ayahs) {
      pages.putIfAbsent(ayah.page, () => []).add(ayah);
    }
    return pages;
  }
}

class MushafAyahItem {
  final AyahModel ayah;
  final int surahNumber;
  final String surahName;

  const MushafAyahItem({
    required this.ayah,
    required this.surahNumber,
    required this.surahName,
  });

  String get cleanSurahName =>
      surahName.replaceFirst(RegExp(r'^سُورَةُ\s+'), '').trim();
}

class JuzStartInfo {
  final int juz;
  final int page;
  final int surahNumber;
  final String surahName;
  final int ayahNumber;

  const JuzStartInfo({
    required this.juz,
    required this.page,
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
  });
}

class HizbStartInfo {
  final int hizb;
  final int page;
  final int surahNumber;
  final String surahName;
  final int ayahNumber;

  const HizbStartInfo({
    required this.hizb,
    required this.page,
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
  });
}

class QuranSearchResult {
  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final int page;
  final int juz;
  final String text;

  const QuranSearchResult({
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.page,
    required this.juz,
    required this.text,
  });
}

/// Read-only access to the bundled Quran text (surahs, pages, juz/hizb starts
/// and ayah search). Named `QuranTextRepository` to avoid clashing with the
/// domain-level `QuranRepository` (reading-progress persistence).
class QuranTextRepository {
  static final QuranTextRepository _instance = QuranTextRepository._internal();
  factory QuranTextRepository() => _instance;
  QuranTextRepository._internal();

  /// Creates a fresh, non-singleton instance (tests only).
  @visibleForTesting
  QuranTextRepository.forTesting();

  Map<int, SurahFullModel>? _surahsCache;
  Map<int, List<MushafAyahItem>>? _pagesMap;
  List<JuzStartInfo>? _juzStarts;
  List<HizbStartInfo>? _hizbStarts;
  List<({QuranSearchResult item, String normalized, String skeleton})>? _searchIndex;
  bool _isLoading = false;

  static String normalizeArabic(String input) =>
      ArabicSearchNormalizer.normalize(input);

  Future<void> _loadQuranData() async {
    if (_surahsCache != null) return;
    if (_isLoading) {
      while (_isLoading) {
        await Future.delayed(const Duration(milliseconds: 50));
      }
      return;
    }

    _isLoading = true;
    try {
      final jsonString = await rootBundle.loadString('assets/data/quran_uthmani.json');
      loadFromJsonString(jsonString);
    } finally {
      _isLoading = false;
    }
  }

  /// Parses the Quran JSON (api.alquran.cloud format) and builds all caches.
  /// Public so tests can feed the asset file without a Flutter binding.
  @visibleForTesting
  void loadFromJsonString(String jsonString) {
      final decoded = json.decode(jsonString) as Map<String, dynamic>;
      final surahsList = (decoded['data']['surahs'] as List<dynamic>);

      final cache = <int, SurahFullModel>{};
      final pages = <int, List<MushafAyahItem>>{};
      final juzMap = <int, JuzStartInfo>{};
      final hizbMap = <int, HizbStartInfo>{};
      final searchIdx = <({QuranSearchResult item, String normalized, String skeleton})>[];

      for (final s in surahsList) {
        final surahMap = s as Map<String, dynamic>;
        final num = surahMap['number'] as int;
        final name = (surahMap['name'] as String)
            .replaceFirst(RegExp(r'^سُورَةُ\s+'), '')
            .trim();
        final ayahs = (surahMap['ayahs'] as List<dynamic>)
            .map((a) => AyahModel.fromJson(a as Map<String, dynamic>))
            .toList();

        cache[num] = SurahFullModel(
          number: num,
          nameArabic: name,
          englishName: surahMap['englishName'] as String,
          revelationType: surahMap['revelationType'] as String,
          ayahs: ayahs,
        );

        for (final ayah in ayahs) {
          pages.putIfAbsent(ayah.page, () => []).add(
            MushafAyahItem(
              ayah: ayah,
              surahNumber: num,
              surahName: name,
            ),
          );
          juzMap.putIfAbsent(
            ayah.juz,
            () => JuzStartInfo(
              juz: ayah.juz,
              page: ayah.page,
              surahNumber: num,
              surahName: name,
              ayahNumber: ayah.numberInSurah,
            ),
          );
          final hizb = ((ayah.hizbQuarter - 1) ~/ 4) + 1;
          hizbMap.putIfAbsent(
            hizb,
            () => HizbStartInfo(
              hizb: hizb,
              page: ayah.page,
              surahNumber: num,
              surahName: name,
              ayahNumber: ayah.numberInSurah,
            ),
          );
          final display = ayah.getUthmaniTextForSurah(num);
          final normalized = normalizeArabic(display);
          searchIdx.add((
            item: QuranSearchResult(
              surahNumber: num,
              surahName: name,
              ayahNumber: ayah.numberInSurah,
              page: ayah.page,
              juz: ayah.juz,
              text: display,
            ),
            normalized: normalized,
            skeleton: ArabicSearchNormalizer.skeleton(normalized),
          ));
        }
      }
      _surahsCache = cache;
      _pagesMap = pages;
      _juzStarts = juzMap.values.toList()..sort((a, b) => a.juz.compareTo(b.juz));
      _hizbStarts = hizbMap.values.toList()
        ..sort((a, b) => a.hizb.compareTo(b.hizb));
      _searchIndex = searchIdx;
  }

  Future<SurahFullModel> getSurah(int surahNumber) async {
    await _loadQuranData();
    final surah = _surahsCache?[surahNumber];
    if (surah == null) {
      throw Exception('Surah $surahNumber not found');
    }
    return surah;
  }

  Future<List<AyahModel>> getAyahs(int surahNumber) async {
    final surah = await getSurah(surahNumber);
    return surah.ayahs;
  }

  Future<Map<int, List<MushafAyahItem>>> getAllPages() async {
    await _loadQuranData();
    return _pagesMap ?? {};
  }

  Future<List<MushafAyahItem>> getPageAyahs(int pageNumber) async {
    final pages = await getAllPages();
    return pages[pageNumber] ?? [];
  }

  Future<List<JuzStartInfo>> getJuzStarts() async {
    await _loadQuranData();
    return _juzStarts ?? [];
  }

  Future<List<HizbStartInfo>> getHizbStarts() async {
    await _loadQuranData();
    return _hizbStarts ?? [];
  }

  /// Searches ayahs. Exact (normalized) matches come first, followed by
  /// looser "skeleton" matches that tolerate Uthmani alef/hamza spelling
  /// differences.
  Future<List<QuranSearchResult>> searchAyahs(String query, {int limit = 80}) async {
    final q = normalizeArabic(query);
    if (q.length < 2) return [];
    await _loadQuranData();
    return _search(q, limit);
  }

  /// Synchronous search over an already-loaded index (tests only).
  @visibleForTesting
  List<QuranSearchResult> searchLoaded(String query, {int limit = 80}) {
    final q = normalizeArabic(query);
    if (q.length < 2) return [];
    return _search(q, limit);
  }

  List<QuranSearchResult> _search(String q, int limit) {
    final idx = _searchIndex ?? [];
    final results = <QuranSearchResult>[];
    final matched = <int>{};
    for (var i = 0; i < idx.length; i++) {
      if (idx[i].normalized.contains(q)) {
        results.add(idx[i].item);
        matched.add(i);
        if (results.length >= limit) return results;
      }
    }
    final qs = ArabicSearchNormalizer.skeleton(q);
    if (qs.length < 2) return results;
    for (var i = 0; i < idx.length; i++) {
      if (matched.contains(i)) continue;
      if (idx[i].skeleton.contains(qs)) {
        results.add(idx[i].item);
        if (results.length >= limit) break;
      }
    }
    return results;
  }
}
