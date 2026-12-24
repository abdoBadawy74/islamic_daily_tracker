import 'dart:async';

import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/domain/repositories/settings_repository.dart';

/// Runs async tasks one after another (a simple async mutex).
class SerialTaskQueue {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() task) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        completer.complete(await task());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }
}

/// Serializes every read-modify-write of [AppSettings] so quick consecutive
/// changes (toggling several switches) never overwrite each other.
///
/// All code that changes settings should go through [update].
class SettingsUpdateQueue {
  SettingsUpdateQueue._();

  static final SerialTaskQueue _queue = SerialTaskQueue();

  /// Reads the latest settings, applies [mutate], saves, and returns the
  /// saved value. Runs strictly after any previously queued update.
  static Future<AppSettings> update(
    SettingsRepository repo,
    AppSettings Function(AppSettings current) mutate,
  ) {
    return _queue.run(() async {
      final current = await repo.getSettings();
      final updated = mutate(current);
      await repo.saveAllSettings(updated);
      return updated;
    });
  }
}
