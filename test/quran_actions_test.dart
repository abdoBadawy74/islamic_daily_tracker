import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/data/models/quran_progress.dart';
import 'package:islamic_daily_tracker/domain/repositories/quran_repository.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/utils/quran_number_input.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';

class FakeQuranRepository implements QuranRepository {
  final Map<String, QuranProgress> rows = {};
  QuranLastPosition? lastPosition;
  QuranWirdWorship? wird;
  final Map<String, int> wirdValues = {};
  final Map<String, bool> wirdCompleted = {};

  static String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<QuranProgress?> getProgressByDate(DateTime date) async => rows[_d(date)];

  @override
  Future<void> saveProgress(QuranProgress progress) async =>
      rows[_d(progress.date)] = progress;

  @override
  Future<List<QuranProgress>> getProgressByDateRange(DateTime s, DateTime e) async =>
      rows.values.toList();

  @override
  Future<int> getTotalPagesRead() async =>
      rows.values.fold<int>(0, (a, r) => a + r.pagesRead);

  @override
  Future<QuranLastPosition?> getLastPosition() async => lastPosition;

  @override
  Future<void> saveLastPosition(QuranLastPosition position) async =>
      lastPosition = position;

  @override
  Future<QuranWirdWorship?> getQuranWirdWorship() async => wird;

  @override
  Future<int> getQuranWirdValue(String worshipId, DateTime date) async =>
      wirdValues[_d(date)] ?? 0;

  @override
  Future<void> upsertQuranWirdRecord({
    required QuranWirdWorship worship,
    required DateTime date,
    required int quarters,
  }) async {
    wirdValues[_d(date)] = quarters;
    wirdCompleted[_d(date)] = quarters >= worship.target;
  }
}

void main() {
  ProviderContainer make(FakeQuranRepository repo) {
    final c = ProviderContainer(overrides: [
      quranRepositoryProvider.overrideWithValue(repo),
      appSettingsProvider.overrideWith((ref) async => const AppSettings()),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  final todayKey = FakeQuranRepository._d(DateTime.now());

  test('logReading adds to today and mirrors into the ورد القرآن record', () async {
    final repo = FakeQuranRepository()
      ..wird = const QuranWirdWorship(id: 'w1', target: 4);
    final c = make(repo);
    final actions = c.read(quranActionsProvider);

    await actions.logReading(pagesRead: 1, surahNumber: 2, surahName: 'البقرة', ayahNumber: 20);
    expect(repo.rows[todayKey]!.pagesRead, 1);
    expect(repo.rows[todayKey]!.dailyTarget, 4, reason: 'uses worship target');
    expect(repo.wirdValues[todayKey], 1);
    expect(repo.wirdCompleted[todayKey], isFalse);

    await actions.logReading(pagesRead: 3);
    expect(repo.rows[todayKey]!.pagesRead, 4);
    expect(repo.wirdValues[todayKey], 4);
    expect(repo.wirdCompleted[todayKey], isTrue);
    expect(repo.lastPosition!.surahNumber, 2);
    expect(repo.lastPosition!.ayahNumber, 20);
  });

  test('logReading builds on progress already counted on the home card', () async {
    final repo = FakeQuranRepository()
      ..wird = const QuranWirdWorship(id: 'w1', target: 4);
    repo.wirdValues[todayKey] = 2;
    final c = make(repo);
    await c.read(quranActionsProvider).logReading(pagesRead: 1);
    expect(repo.rows[todayKey]!.pagesRead, 3);
    expect(repo.wirdValues[todayKey], 3);
  });

  test('without the worship, falls back to the settings target', () async {
    final repo = FakeQuranRepository();
    final c = make(repo);
    await c.read(quranActionsProvider).logReading(pagesRead: 2);
    expect(repo.rows[todayKey]!.dailyTarget, const AppSettings().dailyQuranTarget);
    expect(repo.wirdValues, isEmpty);
  });

  test('never writes into a previous day row', () async {
    final repo = FakeQuranRepository();
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yKey = FakeQuranRepository._d(yesterday);
    repo.rows[yKey] = QuranProgress(id: 'y', date: yesterday, pagesRead: 5);
    final c = make(repo);
    await c.read(quranActionsProvider).logReading(pagesRead: 1);
    expect(repo.rows[yKey]!.pagesRead, 5);
    expect(repo.rows[todayKey]!.pagesRead, 1);
  });

  test('updateLastPosition persists independently of daily rows', () async {
    final repo = FakeQuranRepository();
    final c = make(repo);
    await c.read(quranActionsProvider).updateLastPosition(
        surahNumber: 18, surahName: 'الكهف', ayahNumber: 10);
    expect(repo.lastPosition!.surahName, 'الكهف');
    expect(repo.rows, isEmpty);
  });

  group('QuranNumberInput', () {
    test('parses ASCII and Arabic-Indic digits with whitespace', () {
      expect(QuranNumberInput.parseInt(' 12 '), 12);
      expect(QuranNumberInput.parseInt('٦٠٤'), 604);
      expect(QuranNumberInput.parseInt('۱۲'), 12);
      expect(QuranNumberInput.parseInt(''), isNull);
      expect(QuranNumberInput.parseInt('  '), isNull);
      expect(QuranNumberInput.parseInt('abc'), isNull);
    });
  });
}
