import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/firebase_options.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class FirebaseMessagingService {
  static final FirebaseMessagingService _instance =
      FirebaseMessagingService._internal();
  factory FirebaseMessagingService() => _instance;
  FirebaseMessagingService._internal();

  bool _initialized = false;

  /// Registers FCM listeners and the topic subscription. Never shows a
  /// permission prompt (see [requestPermission]) and never blocks on the
  /// network: the topic subscription runs in the background with a timeout.
  /// Completes when Firebase.initializeApp (started in main) has finished
  /// or failed. Messaging calls must wait for it.
  static Future<void> firebaseReady = Future.value();

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await firebaseReady;
    if (Firebase.apps.isEmpty) return; // init failed/timed out: skip FCM

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification != null) {
        NotificationService().showFcmNotification(
          title: notification.title ?? 'محراب الطاعة',
          body: notification.body ?? '',
        );
      }
    });

    unawaited(
      FirebaseMessaging.instance
          .subscribeToTopic('all_users')
          .timeout(const Duration(seconds: 15))
          .catchError((Object e) {
        if (kDebugMode) debugPrint('FCM topic subscribe failed: $e');
      }),
    );
  }

  /// Asks the OS for notification permission via FCM (iOS / Android 13+).
  /// Call only from an explained, user-initiated permission flow.
  Future<bool> requestPermission() async {
    await firebaseReady;
    if (Firebase.apps.isEmpty) return false;
    try {
      final result = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      return result.authorizationStatus == AuthorizationStatus.authorized ||
          result.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }
}
