import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/services/settings_update_queue.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/domain/repositories/settings_repository.dart';

/// Repository with slow, async reads/writes to expose lost updates.
class _SlowRepo implements SettingsRepository {
  AppSettings stored = const AppSettings();

  @override
  Future<AppSettings> getSettings() async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return stored;
  }

  @override
  Future<void> saveAllSettings(AppSettings settings) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    stored = settings;
  }

  @override
  Future<void> saveSetting(String key, String value) async {}

  @override
  Future<void> resetAllData() async {}
}

void main() {
  test('concurrent updates are serialized; none is lost', () async {
    final repo = _SlowRepo();
    await Future.wait([
      SettingsUpdateQueue.update(
          repo, (s) => s.copyWith(fastingMonThuNotifEnabled: false)),
      SettingsUpdateQueue.update(
          repo, (s) => s.copyWith(fastingWhiteDaysNotifEnabled: false)),
      SettingsUpdateQueue.update(repo, (s) => s.copyWith(madhab: 'hanafi')),
      SettingsUpdateQueue.update(
          repo, (s) => s.copyWith(calculationMethod: 'ummAlQura')),
    ]);
    expect(repo.stored.fastingMonThuNotifEnabled, isFalse);
    expect(repo.stored.fastingWhiteDaysNotifEnabled, isFalse);
    expect(repo.stored.madhab, 'hanafi');
    expect(repo.stored.calculationMethod, 'ummAlQura');
  });

  test('a failing task does not block the queue', () async {
    final q = SerialTaskQueue();
    final order = <int>[];
    final f1 = q.run(() async {
      order.add(1);
      throw StateError('boom');
    });
    final f2 = q.run(() async {
      order.add(2);
      return 2;
    });
    await expectLater(f1, throwsStateError);
    expect(await f2, 2);
    expect(order, [1, 2]);
  });
}
