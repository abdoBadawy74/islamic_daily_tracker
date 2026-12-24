import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/services/settings_update_queue.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

/// Applies settings-screen changes immediately. Every write goes through
/// [SettingsUpdateQueue] so rapid changes never overwrite each other.
class SettingsController {
  final Ref _ref;
  SettingsController(this._ref);

  Future<AppSettings> _update(
    AppSettings Function(AppSettings current) mutate, {
    bool resyncNotifications = false,
  }) async {
    final updated = await SettingsUpdateQueue.update(
      _ref.read(settingsRepositoryProvider),
      mutate,
    );
    _ref.invalidate(appSettingsProvider);
    if (resyncNotifications) {
      await NotificationService().syncAllNotifications(updated);
    }
    return updated;
  }

  Future<void> setUserName(String name) async {
    final trimmed = name.trim();
    final current = await _ref.read(settingsRepositoryProvider).getSettings();
    if (current.userName == trimmed) return;
    await _update((s) => s.copyWith(userName: trimmed));
  }

  Future<void> setRamadanMode(bool enabled) async {
    await _update((s) => s.copyWith(isRamadanMode: enabled));
    _ref.invalidate(activeWorshipsProvider);
  }

  Future<void> setCalculationMethod(String method) => _update(
        (s) => s.copyWith(calculationMethod: method),
        resyncNotifications: true,
      );

  Future<void> setMadhab(String madhab) => _update(
        (s) => s.copyWith(madhab: madhab),
        resyncNotifications: true,
      );

  Future<void> setHijriAdjustment(int days) => _update(
        (s) => s.copyWith(hijriAdjustment: days.clamp(-2, 2)),
        resyncNotifications: true,
      );

  /// Picks a preset city, switching off auto-location and applying the
  /// city's customary calculation method (the user can change it after).
  Future<void> selectPresetCity(CityLocation city) {
    return _ref.read(homeActionsProvider).updateLocation(
          latitude: city.latitude,
          longitude: city.longitude,
          locationName: city.name,
          autoLocationEnabled: false,
          calculationMethod: PrayerTimeService.defaultMethodForCity(city.name),
        );
  }
}

final settingsControllerProvider = Provider<SettingsController>((ref) {
  return SettingsController(ref);
});
