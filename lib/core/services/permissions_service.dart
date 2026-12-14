import 'package:flutter/foundation.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:permission_handler/permission_handler.dart';

class AppPermissionsStatus {
  final bool notifications;
  final bool location;
  final bool batteryUnrestricted;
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

  static Future<void> requestAllRequiredPermissions() async {
    try {
      // 1. Notifications + Exact Alarms
      await NotificationService().requestPermissions();

      // 2. Location (for automatic prayer times & Qibla)
      final locStatus = await Permission.locationWhenInUse.status;
      if (!locStatus.isGranted && !locStatus.isPermanentlyDenied) {
        await Permission.locationWhenInUse.request();
      }

      // 3. Exact Alarm (Android 12+)
      if (defaultTargetPlatform == TargetPlatform.android) {
        final alarmStatus = await Permission.scheduleExactAlarm.status;
        if (!alarmStatus.isGranted) {
          await Permission.scheduleExactAlarm.request();
        }

        // 4. Ignore Battery Optimizations (so background prayer alerts aren't killed)
        final batteryStatus = await Permission.ignoreBatteryOptimizations.status;
        if (!batteryStatus.isGranted) {
          await Permission.ignoreBatteryOptimizations.request();
        }
      }
    } catch (_) {
      // Non-fatal on unsupported platforms
    }
  }

  static Future<AppPermissionsStatus> getStatus() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      final notif = await Permission.notification.isGranted;
      final loc = await Permission.locationWhenInUse.isGranted;
      return AppPermissionsStatus(
        notifications: notif,
        location: loc,
        batteryUnrestricted: true,
        exactAlarm: true,
      );
    }

    final notif = await Permission.notification.isGranted;
    final loc = await Permission.locationWhenInUse.isGranted;
    final battery = await Permission.ignoreBatteryOptimizations.isGranted;
    final exactAlarm = await Permission.scheduleExactAlarm.isGranted;

    return AppPermissionsStatus(
      notifications: notif,
      location: loc,
      batteryUnrestricted: battery,
      exactAlarm: exactAlarm,
    );
  }
}
