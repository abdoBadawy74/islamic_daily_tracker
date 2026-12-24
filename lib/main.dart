import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/firebase_messaging_service.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_theme.dart';
import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/features/quran/services/quran_library_bootstrap.dart';
import 'package:islamic_daily_tracker/features/splash/presentation/screens/splash_screen.dart';
import 'package:islamic_daily_tracker/firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase is only needed for push messaging: start it now but never let
  // it delay the first frame. FirebaseMessagingService.init() awaits it.
  FirebaseMessagingService.firebaseReady = Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  ).timeout(const Duration(seconds: 8)).then((_) {}).catchError((Object e) {
    debugPrint('Firebase init failed: $e');
  });

  // Open/migrate the database in the background; the splash (and every
  // datasource) awaits the same shared future, so the first frame is
  // drawn immediately instead of after seeding.
  unawaited(DatabaseHelper().database);

  // Local notifications + timezone: started now, awaited lazily by the
  // first sync so the first frame isn't delayed.
  unawaited(NotificationService().init());

  runApp(
    const ProviderScope(
      child: IslamicDailyTrackerApp(),
    ),
  );

  // quran_library (Mushaf pages): GetStorage + Qur'an data. Started after
  // the splash so it never competes with it; the reader awaits the same
  // future if opened earlier.
  QuranLibraryBootstrap.warmUpLater();
}

class IslamicDailyTrackerApp extends ConsumerStatefulWidget {
  const IslamicDailyTrackerApp({super.key});

  @override
  ConsumerState<IslamicDailyTrackerApp> createState() =>
      _IslamicDailyTrackerAppState();
}

class _IslamicDailyTrackerAppState
    extends ConsumerState<IslamicDailyTrackerApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Keep the rolling prayer-alarm window fresh (new day, timezone/DST
    // change, or several hours in the background).
    unawaited(() async {
      try {
        final settings =
            await ref.read(settingsRepositoryProvider).getSettings();
        await NotificationService().refreshIfStale(settings);
      } catch (_) {}
    }());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'محراب الطاعة',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('ar', 'SA'),
      supportedLocales: const [
        Locale('ar', 'SA'),
        Locale('ar', ''),
        Locale('en', ''),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox(),
        );
      },
      home: const SplashScreen(),
    );
  }
}
