import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/prayer_status.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/prayer_repository.dart';
import 'package:islamic_daily_tracker/domain/repositories/settings_repository.dart';
import 'package:islamic_daily_tracker/domain/repositories/worship_repository.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// In-memory WorshipRepository with the same (worship_id, date) upsert
/// semantics as WorshipLocalDatasource.
class FakeWorshipRepository implements WorshipRepository {
  final List<WorshipModel> worships;
  final Map<String, DailyRecord> records = {};
  int saveCalls = 0;

  FakeWorshipRepository(this.worships, {List<DailyRecord> seed = const []}) {
    for (final r in seed) {
      records['${r.worshipId}|${dayKey(r.date)}'] = r;
    }
  }

  DailyRecord? recordFor(String worshipId, DateTime date) =>
      records['$worshipId|${dayKey(date)}'];

  @override
  Future<List<WorshipModel>> getAllWorships({
    bool includeInactive = false,
    bool includeRamadan = false,
  }) async => worships
      .where((w) => includeInactive || w.isActive)
      .where((w) => includeRamadan || !w.isRamadanOnly)
      .toList();

  @override
  Future<void> addWorship(WorshipModel worship) async => worships.add(worship);

  @override
  Future<void> updateWorship(WorshipModel worship) async {
    final i = worships.indexWhere((w) => w.id == worship.id);
    if (i >= 0) worships[i] = worship;
  }

  @override
  Future<void> deleteWorship(String id) async =>
      worships.removeWhere((w) => w.id == id);

  @override
  Future<List<DailyRecord>> getRecordsByDate(DateTime date) async => records
      .values
      .where((r) => dayKey(r.date) == dayKey(date))
      .toList();

  @override
  Future<void> saveRecord(DailyRecord record) async {
    saveCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 2));
    // Stored dates are date-only strings, like the SQL datasource.
    final d = DateTime.parse(dayKey(record.date));
    records['${record.worshipId}|${dayKey(d)}'] = record.copyWith(date: d);
  }

  @override
  Future<List<DailyRecord>> getRecordsByDateRange(
    DateTime start,
    DateTime end,
  ) async {
    final s = dayKey(start), e = dayKey(end);
    return records.values.where((r) {
      final k = dayKey(r.date);
      return k.compareTo(s) >= 0 && k.compareTo(e) <= 0;
    }).toList();
  }
}

class FakePrayerRepository implements PrayerRepository {
  final Map<String, PrayerStatus> byKey = {};

  @override
  Future<List<PrayerStatus>> getPrayersByDate(DateTime date) async => byKey
      .values
      .where((p) => dayKey(p.date) == dayKey(date))
      .toList();

  @override
  Future<void> savePrayerStatus(PrayerStatus status) async {
    byKey['${status.prayerName}|${dayKey(status.date)}'] = status;
  }

  @override
  Future<List<PrayerStatus>> getPrayerStatsByDateRange(
    DateTime start,
    DateTime end,
  ) async {
    final s = dayKey(start), e = dayKey(end);
    return byKey.values.where((p) {
      final k = dayKey(p.date);
      return k.compareTo(s) >= 0 && k.compareTo(e) <= 0;
    }).toList();
  }

  @override
  Future<Map<String, dynamic>> getPrayerStatistics(
    DateTime start,
    DateTime end,
  ) async => {};
}

class FakeSettingsRepository implements SettingsRepository {
  AppSettings settings;
  FakeSettingsRepository([this.settings = const AppSettings()]);

  @override
  Future<AppSettings> getSettings() async => settings;

  @override
  Future<void> saveSetting(String key, String value) async {}

  @override
  Future<void> saveAllSettings(AppSettings s) async => settings = s;

  @override
  Future<void> resetAllData() async {}
}

WorshipModel worship(
  String id,
  String name, {
  WorshipType type = WorshipType.boolean_,
  String category = 'fasting',
  int? target,
  String? seedKey,
  bool ramadanOnly = false,
  DateTime? createdAt,
}) => WorshipModel(
  id: id,
  name: name,
  type: type,
  category: category,
  iconName: category == 'fasting' ? 'fasting' : 'default',
  target: target,
  seedKey: seedKey,
  isRamadanOnly: ramadanOnly,
  createdAt: createdAt ?? DateTime(2020),
);

List<Override> homeOverrides({
  required FakeWorshipRepository worships,
  FakePrayerRepository? prayers,
  FakeSettingsRepository? settings,
  required DateTime selectedDate,
}) => [
  worshipRepositoryProvider.overrideWithValue(worships),
  prayerRepositoryProvider.overrideWithValue(
    prayers ?? FakePrayerRepository(),
  ),
  settingsRepositoryProvider.overrideWithValue(
    settings ?? FakeSettingsRepository(),
  ),
  selectedDateProvider.overrideWith((ref) => selectedDate),
];

/// Wraps [child] in an RTL MaterialApp inside a ProviderScope.
Widget wrapApp(Widget child, List<Override> overrides) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  ),
);
