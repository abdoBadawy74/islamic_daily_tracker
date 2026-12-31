import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';
import 'package:path_provider/path_provider.dart';

enum QuranStudySource {
  gharibMuyassar,
  gharibSiraj,
  tafsirMuyassar,
  tafsirMukhtasar,
  asbabMuharrar,
}

extension QuranStudySourceMeta on QuranStudySource {
  String get shortLabel {
    switch (this) {
      case QuranStudySource.gharibMuyassar:
        return 'الميسر في الغريب';
      case QuranStudySource.gharibSiraj:
        return 'السراج في الغريب';
      case QuranStudySource.tafsirMuyassar:
        return 'التفسير الميسر';
      case QuranStudySource.tafsirMukhtasar:
        return 'المختصر في التفسير';
      case QuranStudySource.asbabMuharrar:
        return 'المحرر في أسباب النزول';
    }
  }

  String get fullTitle {
    switch (this) {
      case QuranStudySource.gharibMuyassar:
        return 'الميسر في غريب القرآن (مجمع الملك فهد)';
      case QuranStudySource.gharibSiraj:
        return 'السراج في بيان غريب القرآن (د. محمد الخضيري)';
      case QuranStudySource.tafsirMuyassar:
        return 'التفسير الميسر (مجمع الملك فهد)';
      case QuranStudySource.tafsirMukhtasar:
        return 'المختصر في تفسير القرآن الكريم (مركز تفسير)';
      case QuranStudySource.asbabMuharrar:
        return 'المحرر في أسباب نزول القرآن (د. خالد بن سليمان المزيني)';
    }
  }

  String get assetPath {
    switch (this) {
      case QuranStudySource.gharibMuyassar:
        return 'assets/data/gharib_muyassar.json';
      case QuranStudySource.gharibSiraj:
        return 'assets/data/gharib_siraj.json';
      case QuranStudySource.tafsirMuyassar:
        return 'assets/data/tafsir_muyassar.json';
      case QuranStudySource.tafsirMukhtasar:
        return 'assets/data/tafsir_mukhtasar.json';
      case QuranStudySource.asbabMuharrar:
        return 'assets/data/asbab_muharrar.json';
    }
  }

  bool get isGharib =>
      this == QuranStudySource.gharibMuyassar ||
      this == QuranStudySource.gharibSiraj;
}

class GharibWordMeaning {
  final String word;
  final String meaning;

  const GharibWordMeaning({required this.word, required this.meaning});
}

class QuranStudyEntry {
  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final String rawText;
  final List<GharibWordMeaning> words;

  const QuranStudyEntry({
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.rawText,
    required this.words,
  });
}

class MushafBookmark {
  final int page;
  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final DateTime createdAt;

  const MushafBookmark({
    required this.page,
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'page': page,
        'surahNumber': surahNumber,
        'surahName': surahName,
        'ayahNumber': ayahNumber,
        'createdAt': createdAt.toIso8601String(),
      };

  factory MushafBookmark.fromJson(Map<String, dynamic> json) => MushafBookmark(
        page: json['page'] as int,
        surahNumber: json['surahNumber'] as int,
        surahName: json['surahName'] as String,
        ayahNumber: json['ayahNumber'] as int? ?? 1,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class QuranTafsirRepository {
  static final QuranTafsirRepository _instance =
      QuranTafsirRepository._internal();
  factory QuranTafsirRepository() => _instance;
  QuranTafsirRepository._internal();

  final Map<QuranStudySource, Map<String, Map<String, String>>> _cache = {};
  final Map<QuranStudySource, bool> _loading = {};

  Future<Map<String, Map<String, String>>> _loadSource(
      QuranStudySource source) async {
    final existing = _cache[source];
    if (existing != null) return existing;
    while (_loading[source] == true) {
      await Future.delayed(const Duration(milliseconds: 40));
    }
    if (_cache[source] != null) return _cache[source]!;

    _loading[source] = true;
    try {
      final raw = await rootBundle.loadString(source.assetPath);
      final decoded = json.decode(raw) as Map<String, dynamic>;
      final parsed = <String, Map<String, String>>{};
      decoded.forEach((surahKey, val) {
        if (val is Map) {
          final ayahsMap = <String, String>{};
          val.forEach((ayahKey, text) {
            if (text != null) {
              final s = text.toString().trim();
              if (s.isNotEmpty) {
                ayahsMap[ayahKey.toString()] = s;
              }
            }
          });
          if (ayahsMap.isNotEmpty) {
            parsed[surahKey] = ayahsMap;
          }
        }
      });
      _cache[source] = parsed;
      return parsed;
    } finally {
      _loading[source] = false;
    }
  }

  /// Preloads Gharib Al-Quran (Al-Muyassar) so page indicators appear smoothly.
  Future<void> ensureGharibLoaded() async {
    await _loadSource(QuranStudySource.gharibMuyassar);
  }

  bool hasGharibCached(int surahNumber, int ayahNumber) {
    final m = _cache[QuranStudySource.gharibMuyassar];
    if (m == null) return false;
    final text = m[surahNumber.toString()]?[ayahNumber.toString()];
    return text != null && text.isNotEmpty;
  }

  Future<String?> getEntry(
    QuranStudySource source,
    int surahNumber,
    int ayahNumber,
  ) async {
    final data = await _loadSource(source);
    return data[surahNumber.toString()]?[ayahNumber.toString()];
  }

  Future<List<QuranStudyEntry>> getEntriesForPage(
    QuranStudySource source,
    List<MushafAyahItem> pageAyahs,
  ) async {
    final data = await _loadSource(source);
    final entries = <QuranStudyEntry>[];
    for (final item in pageAyahs) {
      final text =
          data[item.surahNumber.toString()]?[item.ayah.numberInSurah.toString()];
      if (text == null || text.isEmpty) continue;
      entries.add(
        QuranStudyEntry(
          surahNumber: item.surahNumber,
          surahName: item.cleanSurahName,
          ayahNumber: item.ayah.numberInSurah,
          rawText: text,
          words: source.isGharib ? parseGharibWords(text) : const [],
        ),
      );
    }
    return entries;
  }

  /// Parses lines like `﴿ٱلۡحَمۡدُ﴾: الثَّناءُ على اللهِ` or `رَبِّ: الرَّبُّ المُرَبِّي`.
  static List<GharibWordMeaning> parseGharibWords(String raw) {
    final lines = raw
        .split(RegExp(r'\n+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final pairs = <GharibWordMeaning>[];
    for (final line in lines) {
      final idx = line.indexOf(':');
      if (idx > 0 && idx < 90) {
        final word = line
            .substring(0, idx)
            .replaceAll('﴿', '')
            .replaceAll('﴾', '')
            .replaceAll('{', '')
            .replaceAll('}', '')
            .trim();
        final meaning = line.substring(idx + 1).trim();
        if (word.isNotEmpty && meaning.isNotEmpty) {
          pairs.add(GharibWordMeaning(word: word, meaning: meaning));
          continue;
        }
      }
      pairs.add(GharibWordMeaning(word: '', meaning: line));
    }
    return pairs;
  }

  // Bookmarks persistence
  Future<File> _bookmarksFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/quran_bookmarks.json');
  }

  Future<List<MushafBookmark>> loadBookmarks() async {
    try {
      final f = await _bookmarksFile();
      if (!await f.exists()) return [];
      final raw = await f.readAsString();
      final list = json.decode(raw) as List<dynamic>;
      return list
          .map((e) => MushafBookmark.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (_) {
      return [];
    }
  }

  Future<void> saveBookmarks(List<MushafBookmark> bookmarks) async {
    final f = await _bookmarksFile();
    await f.writeAsString(
      json.encode(bookmarks.map((b) => b.toJson()).toList()),
    );
  }
}

final quranTafsirRepositoryProvider = Provider<QuranTafsirRepository>((ref) {
  return QuranTafsirRepository();
});

final gharibPreloadProvider = FutureProvider<void>((ref) async {
  await ref.watch(quranTafsirRepositoryProvider).ensureGharibLoaded();
});

class MushafBookmarksNotifier extends StateNotifier<List<MushafBookmark>> {
  final QuranTafsirRepository _repo;

  MushafBookmarksNotifier(this._repo) : super(const []) {
    _load();
  }

  Future<void> _load() async {
    state = await _repo.loadBookmarks();
  }

  Future<void> toggleBookmark({
    required int page,
    required int surahNumber,
    required String surahName,
    int ayahNumber = 1,
  }) async {
    final exists = state.any((b) => b.page == page);
    List<MushafBookmark> next;
    if (exists) {
      next = state.where((b) => b.page != page).toList();
    } else {
      next = [
        MushafBookmark(
          page: page,
          surahNumber: surahNumber,
          surahName: surahName,
          ayahNumber: ayahNumber,
          createdAt: DateTime.now(),
        ),
        ...state,
      ];
    }
    state = next;
    await _repo.saveBookmarks(next);
  }

  /// Adds a bookmark for [page] or updates the existing one to point at the
  /// given surah/ayah. Never removes. Returns `true` if an existing bookmark
  /// on that page was updated, `false` if a new one was added.
  Future<bool> setBookmark({
    required int page,
    required int surahNumber,
    required String surahName,
    required int ayahNumber,
  }) async {
    final existed = state.any((b) => b.page == page);
    final next = [
      MushafBookmark(
        page: page,
        surahNumber: surahNumber,
        surahName: surahName,
        ayahNumber: ayahNumber,
        createdAt: DateTime.now(),
      ),
      ...state.where((b) => b.page != page),
    ];
    state = next;
    await _repo.saveBookmarks(next);
    return existed;
  }

  Future<void> removePage(int page) async {
    final next = state.where((b) => b.page != page).toList();
    state = next;
    await _repo.saveBookmarks(next);
  }
}

final mushafBookmarksProvider =
    StateNotifierProvider<MushafBookmarksNotifier, List<MushafBookmark>>((ref) {
  return MushafBookmarksNotifier(ref.watch(quranTafsirRepositoryProvider));
});
