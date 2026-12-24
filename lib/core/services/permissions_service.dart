import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:islamic_daily_tracker/core/services/firebase_messaging_service.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:permission_handler/permission_handler.dart';

class AppPermissionsStatus {
  final bool notifications;
  final bool location;

  /// Android only; always true on other platforms.
  final bool batteryUnrestricted;

  /// Android 12+ only; always true on other platforms.
  final bool exactAlarm;

  const AppPermissionsStatus({
    required this.notifications,
    required this.location,
    required this.batteryUnrestricted,
    required this.exactAlarm,
  });

  bool get allGranted =>
      notifications && location && batteryUnrestricted && exactAlarm;
}

class PermissionsService {
  PermissionsService._();

  static const MethodChannel _channel = MethodChannel(
    'com.islamictracker/adhan_alarm',
  );

  /// Asked natively: permission_handler always answers "denied" unless the
  /// manifest declares the Play-restricted battery exemption permission.
  static Future<bool> _batteryUnrestricted() async =>
      await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
      true;

  @visibleForTesting
  static Future<void> openBatterySettingsIfRestricted() async {
    if (!await _batteryUnrestricted()) {
      await _channel.invokeMethod<bool>('openBatterySettings');
    }
  }

  static bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  /// Requests everything the app needs, in order. Meant to be called from the
  /// in-app explanation dialog (never at splash).
  static Future<void> requestAllRequiredPermissions() async {
    // 1. Notifications (local notifications + exact alarms on Android, and
    //    the FCM/APNs authorization on iOS).
    try {
      await NotificationService().requestPermissions();
    } catch (_) {}
    try {
      await FirebaseMessagingService().requestPermission();
    } catch (_) {}

    // 2. Location (automatic prayer times & Qibla). Geolocator works on iOS
    //    without permission_handler build macros.
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (_) {}

    if (!_isAndroid) return;

    // 3. Exact alarms (Android 12+) and 4. the system battery settings page.
    try {
      final alarmStatus = await Permission.scheduleExactAlarm.status;
      if (!alarmStatus.isGranted) {
        await Permission.scheduleExactAlarm.request();
      }
    } catch (_) {}
    try {
      await openBatterySettingsIfRestricted();
    } catch (_) {}
  }

  static Future<bool> _locationGranted() async {
    try {
      final perm = await Geolocator.checkPermission();
      return perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _notificationsGranted() async {
    final enabled = await NotificationService().areNotificationsEnabled();
    if (enabled != null) return enabled;
    try {
      return await Permission.notification.isGranted;
    } catch (_) {
      return false;
    }
  }

  static Future<AppPermissionsStatus> getStatus() async {
    final notif = await _notificationsGranted();
    final loc = await _locationGranted();

    if (!_isAndroid) {
      // Exact alarms and battery optimisation don't exist on iOS.
      return AppPermissionsStatus(
        notifications: notif,
        location: loc,
        batteryUnrestricted: true,
        exactAlarm: true,
      );
    }

    bool battery = true;
    bool exactAlarm = true;
    try {
      battery = await _batteryUnrestricted();
    } catch (_) {}
    try {
      exactAlarm = await Permission.scheduleExactAlarm.isGranted;
    } catch (_) {}

    return AppPermissionsStatus(
      notifications: notif,
      location: loc,
      batteryUnrestricted: battery,
      exactAlarm: exactAlarm,
    );
  }
}
