import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/firebase_messaging_service.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/services/settings_update_queue.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/domain/repositories/settings_repository.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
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
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    // Content is fully visible from the first frame; only a gentle scale-in.
    _scaleAnimation = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _controller.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapAndNavigate());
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
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainShell()),
    );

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
          final moved = (detected.lat - settings.latitude).abs() > 0.01 ||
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primaryDark, AppColors.primary, AppColors.emerald],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Center(
          child: RepaintBoundary(
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.goldLight.withValues(alpha: 0.6),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.mosque_rounded,
                      size: 68,
                      color: AppColors.goldLight,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    AppConstants.appName,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'رفيقك اليومي للصلوات والقرآن والأذكار',
                    style: TextStyle(
                      color: AppColors.goldLight.withValues(alpha: 0.95),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
