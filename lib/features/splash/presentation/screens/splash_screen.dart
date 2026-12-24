import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/firebase_messaging_service.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/services/settings_update_queue.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/domain/repositories/settings_repository.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/splash/presentation/widgets/splash_brand_view.dart';
import 'package:islamic_daily_tracker/navigation/main_shell.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

/// Caps the splash duration: waits for [work] but never longer than
/// [maxWait], and never shorter than [minDisplay]. Errors are swallowed.
Future<void> runSplashTasks(
  Future<void> work, {
  Duration minDisplay = const Duration(milliseconds: 1200),
  Duration maxWait = const Duration(milliseconds: 2500),
}) async {
  final started = DateTime.now();
  try {
    await work.timeout(maxWait);
  } catch (_) {
    // Timeout or failure: continue to the app anyway.
  }
  final elapsed = DateTime.now().difference(started);
  if (elapsed < minDisplay) {
    await Future<void>.delayed(minDisplay - elapsed);
  }
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // First frame equals the native launch screen; the brand then unfolds
    // well within the 1.2 s minimum display time.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _bootstrapAndNavigate(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (MediaQuery.of(context).disableAnimations) {
      _controller.value = 1; // Respect "reduce motion".
    } else {
      _controller.forward();
    }
  }

  Future<void> _bootstrapAndNavigate() async {
    // Captured now: background work outlives this screen.
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = container.read(settingsRepositoryProvider);

    AppSettings? settings;
    await runSplashTasks(() async {
      settings = await repo.getSettings();
    }());

    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => const MainShell()));

    // Never block navigation on GPS, notifications or network.
    unawaited(_backgroundStartup(container, repo, settings));
  }

  static Future<void> _backgroundStartup(
    ProviderContainer container,
    SettingsRepository repo,
    AppSettings? loaded,
  ) async {
    try {
      var settings = loaded ?? await repo.getSettings();
      // Schedule with what we have first so alarms never lag behind GPS.
      await NotificationService().syncAllNotifications(settings);

      if (settings.autoLocationEnabled) {
        final detected = await PrayerTimeService.detectLocation(
          requestPermissionIfNeeded: false,
        ).timeout(const Duration(seconds: 20), onTimeout: () => null);
        if (detected != null) {
          final moved =
              (detected.lat - settings.latitude).abs() > 0.01 ||
              (detected.lng - settings.longitude).abs() > 0.01;
          settings = await SettingsUpdateQueue.update(
            repo,
            (current) => current.copyWith(
              latitude: detected.lat,
              longitude: detected.lng,
              locationName: detected.name,
            ),
          );
          container.invalidate(appSettingsProvider);
          if (moved) {
            await NotificationService().syncAllNotifications(settings);
          }
        }
      }
    } catch (_) {
      // Non-fatal.
    }
    try {
      // Listeners + topic only; no permission prompt here.
      await FirebaseMessagingService().init();
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SplashBrandView.background,
      body: RepaintBoundary(child: SplashBrandView(progress: _controller)),
    );
  }
}
