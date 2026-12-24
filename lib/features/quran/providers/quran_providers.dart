import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/quran_progress.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';
import 'package:uuid/uuid.dart';

// Quran Text Repository & Surah Detail Providers
final quranTextRepositoryProvider = Provider<QuranTextRepository>((ref) {
  return QuranTextRepository();
});

final allQuranPagesProvider = FutureProvider<Map<int, List<MushafAyahItem>>>((ref) async {
  final repo = ref.watch(quranTextRepositoryProvider);
  return repo.getAllPages();
});

/// Every ayah of our bundled text keyed by its global number (1..6236), the
/// same "unique" number quran_library uses. Lets the library-rendered Mushaf
/// open our غريب/tafsir sheets for any ayah it reports.
final quranAyahIndexProvider =
    FutureProvider<Map<int, MushafAyahItem>>((ref) async {
  final pages = await ref.watch(allQuranPagesProvider.future);
  return {
    for (final items in pages.values)
      for (final item in items) item.ayah.number: item,
  };
});

final surahDetailProvider =
    FutureProvider.family.autoDispose<SurahFullModel, int>((ref, surahNumber) async {
  final repo = ref.watch(quranTextRepositoryProvider);
  return repo.getSurah(surahNumber);
});

// Search Query for Surahs
final surahSearchQueryProvider = StateProvider<String>((ref) => '');

// Filtered Surah list
final filteredSurahsProvider = Provider<List<SurahInfo>>((ref) {
  final query = ref.watch(surahSearchQueryProvider).trim().toLowerCase();
  if (query.isEmpty) return QuranData.surahs;

  return QuranData.surahs.where((s) {
    return s.nameArabic.contains(query) ||
        s.nameEnglish.toLowerCase().contains(query) ||
        s.number.toString() == query;
  }).toList();
});

/// Today's date (date-only). Rebuilds itself just after midnight so
/// date-dependent providers never keep showing yesterday's data while the
/// app stays open (overdue timers also fire when the app is resumed).
final quranTodayProvider = Provider.autoDispose<DateTime>((ref) {
  // Also follow the app-wide "today" (refreshed on resume by the shell).
  ref.watch(todayProvider);
  final now = DateTime.now();
  final today = AppDateUtils.getDateOnly(now);
  final nextMidnight = DateTime(today.year, today.month, today.day + 1);
  final timer = Timer(
    nextMidnight.difference(now) + const Duration(seconds: 1),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return today;
});

/// Last reading position (persists across days).
final quranLastPositionProvider =
    FutureProvider.autoDispose<QuranLastPosition?>((ref) async {
  final repo = ref.watch(quranRepositoryProvider);
  return repo.getLastPosition();
});

/// Effective daily target in quarters: the home "ورد القرآن" worship target
/// when that worship exists, otherwise the app setting.
Future<int> _resolveDailyTarget(Ref ref, QuranWirdWorship? wird) async {
  if (wird != null) return wird.target;
  final settings = await ref.read(appSettingsProvider.future);
  return settings.dailyQuranTarget;
}

// Today's Quran Progress
final todayQuranProgressProvider = FutureProvider.autoDispose<QuranProgress>((ref) async {
  final repo = ref.watch(quranRepositoryProvider);
  final today = ref.watch(quranTodayProvider);
  // Recompute when settings or the home worship records change.
  ref.watch(appSettingsProvider);
  ref.watch(dailyRecordsProvider);
  final lastPosition = await ref.watch(quranLastPositionProvider.future);

  final wird = await repo.getQuranWirdWorship();
  final target = await _resolveDailyTarget(ref, wird);
  final homeValue =
      wird != null ? await repo.getQuranWirdValue(wird.id, today) : 0;

  final existing = await repo.getProgressByDate(today);
  final base = existing ??
      QuranProgress(
        id: const Uuid().v4(),
        date: today,
        pagesRead: 0,
      );

  return base.copyWith(
    dailyTarget: target,
    pagesRead: math.max(base.pagesRead, homeValue),
    surahNumber: lastPosition?.surahNumber,
    ayahNumber: lastPosition?.ayahNumber,
    lastSurahName: lastPosition?.surahName,
  );
});

// Total Pages Read overall
final totalPagesReadProvider = FutureProvider.autoDispose<int>((ref) async {
  final repo = ref.watch(quranRepositoryProvider);
  // The home screen logs quarters too.
  ref.watch(dailyRecordsProvider);
  return repo.getTotalPagesRead();
});

// Reading History (last 60 days)
final quranHistoryProvider = FutureProvider.autoDispose<List<QuranProgress>>((ref) async {
  final repo = ref.watch(quranRepositoryProvider);
  final today = ref.watch(quranTodayProvider);
  ref.watch(dailyRecordsProvider);
  final start = today.subtract(const Duration(days: 60));
  final rows = await repo.getProgressByDateRange(start, today);
  // Days whose reading was set back to 0 are not reading history.
  return rows.where((r) => r.pagesRead > 0).toList();
});

// Quran Actions
class QuranActions {
  final Ref _ref;
  final _uuid = const Uuid();

  QuranActions(this._ref);

  /// Adds [pagesRead] quarters to TODAY's reading (always computed fresh, so
  /// it never writes into yesterday's row after midnight) and mirrors the
  /// total into the home "ورد القرآن" daily record.
  Future<void> logReading({
    required int pagesRead,
    int? surahNumber,
    int? ayahNumber,
    String? surahName,
    String? notes,
  }) async {
    final repo = _ref.read(quranRepositoryProvider);
    final today = AppDateUtils.getDateOnly(DateTime.now());

    final wird = await repo.getQuranWirdWorship();
    final target = await _resolveDailyTarget(_ref, wird);
    final homeValue =
        wird != null ? await repo.getQuranWirdValue(wird.id, today) : 0;
    final existing = await repo.getProgressByDate(today);

    final total = math.max(existing?.pagesRead ?? 0, homeValue) + pagesRead;
    final row = (existing ?? QuranProgress(id: _uuid.v4(), date: today)).copyWith(
      date: today,
      pagesRead: total,
      dailyTarget: target,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      lastSurahName: surahName,
      notes: notes,
    );
    await repo.saveProgress(row);

    if (wird != null) {
      await repo.upsertQuranWirdRecord(worship: wird, date: today, quarters: total);
    }
    if (surahNumber != null && surahName != null) {
      await repo.saveLastPosition(QuranLastPosition(
        surahNumber: surahNumber,
        surahName: surahName,
        ayahNumber: ayahNumber,
      ));
    }

    _ref.invalidate(quranLastPositionProvider);
    _ref.invalidate(todayQuranProgressProvider);
    _ref.invalidate(totalPagesReadProvider);
    _ref.invalidate(quranHistoryProvider);
    _ref.invalidate(dailyRecordsProvider);
  }

  /// Remembers where the user stopped. Stored independently of the daily
  /// rows so it is still shown on the next day.
  Future<void> updateLastPosition({
    required int surahNumber,
    required String surahName,
    int? ayahNumber,
  }) async {
    final repo = _ref.read(quranRepositoryProvider);
    await repo.saveLastPosition(QuranLastPosition(
      surahNumber: surahNumber,
      surahName: surahName,
      ayahNumber: ayahNumber,
    ));
    _ref.invalidate(quranLastPositionProvider);
    _ref.invalidate(todayQuranProgressProvider);
  }
}

final quranActionsProvider = Provider<QuranActions>((ref) {
  return QuranActions(ref);
});
