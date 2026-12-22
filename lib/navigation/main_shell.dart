import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/permissions_service.dart';
import 'package:islamic_daily_tracker/core/services/settings_update_queue.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_screen.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/home_screen.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/notes/presentation/screens/notes_screen.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/screens/quran_screen.dart';
import 'package:islamic_daily_tracker/features/radio/presentation/screens/quran_radio_screen.dart';

final bottomNavIndexProvider = StateProvider<int>((ref) => 0);

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  Timer? _midnightTimer;

  static const List<Widget> _screens = [
    HomeScreen(),
    QuranScreen(),
    AzkarScreen(),
    QuranRadioScreen(),
    NotesScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightRollover();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _rollOverDay();
      _scheduleMidnightRollover();
    }
  }

  void _scheduleMidnightRollover() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = AppDateUtils.addDays(AppDateUtils.getDateOnly(now), 1);
    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        _rollOverDay();
        _scheduleMidnightRollover();
      },
    );
  }

  /// Keeps "today" current while the app stays open/backgrounded (#20).
  /// If the user was looking at today, the selected date follows to the new
  /// day; a deliberately chosen past day is left alone.
  void _rollOverDay() {
    if (!mounted) return;
    final newToday = AppDateUtils.getDateOnly(DateTime.now());
    final oldToday = ref.read(todayProvider);
    if (AppDateUtils.isSameDay(oldToday, newToday)) return;
    ref.read(todayProvider.notifier).state = newToday;
    final selected = ref.read(selectedDateProvider);
    if (AppDateUtils.isSameDay(selected, oldToday) ||
        AppDateUtils.isFuture(selected, now: newToday)) {
      ref.read(selectedDateProvider.notifier).state = newToday;
    }
  }

  Future<void> _markPermissionsPromptHandled() async {
    await SettingsUpdateQueue.update(
      ref.read(settingsRepositoryProvider),
      (current) => current.copyWith(permissionsPromptHandled: true),
    );
    ref.invalidate(appSettingsProvider);
  }

  /// In-app permissions explainer: shown at most once (#8). "Later" and
  /// "Grant" both mark it handled; the system settings remain available.
  Future<void> _checkPermissions() async {
    final settings = await ref.read(settingsRepositoryProvider).getSettings();
    if (settings.permissionsPromptHandled || !mounted) return;
    final status = await PermissionsService.getStatus();
    if (!mounted) return;
    if (status.allGranted) {
      await _markPermissionsPromptHandled();
      return;
    }

    final missing = <String>[];
    if (!status.notifications) missing.add('• الإشعارات (لتنبيهات الصلاة والأذان)');
    if (!status.location) missing.add('• الموقع الجغرافي (لحساب مواقيت الصلاة بدقة)');
    if (!status.exactAlarm) missing.add('• المنبه الدقيق (لتشغيل الأذان في موعده)');
    if (!status.batteryUnrestricted) {
      missing.add('• إلغاء تقييد البطارية (لاستمرار التنبيهات في الخلفية)');
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.verified_user_outlined, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(child: Text('صلاحيات مطلوبة')),
          ],
        ),
        content: Text(
          'يحتاج التطبيق إلى الصلاحيات التالية ليعمل الأذان والمواقيت بشكل سليم:\n\n${missing.join('\n')}',
          style: const TextStyle(fontSize: 13, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _markPermissionsPromptHandled();
            },
            child: const Text('لاحقاً'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await PermissionsService.requestAllRequiredPermissions();
              await _markPermissionsPromptHandled();
              // Don't override a manually chosen city (#25): only refresh
              // the GPS location if auto-location is already enabled.
              final current =
                  await ref.read(settingsRepositoryProvider).getSettings();
              if (current.autoLocationEnabled) {
                await ref
                    .read(homeActionsProvider)
                    .refreshAutoLocation(requestPermission: false);
              }
            },
            child: const Text('منح الصلاحيات'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(bottomNavIndexProvider);

    return Scaffold(
      body: IndexedStack(
        index: currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: currentIndex,
          onTap: (index) => ref.read(bottomNavIndexProvider.notifier).state = index,
          selectedFontSize: 11,
          unselectedFontSize: 10,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'الرئيسية',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.menu_book_outlined),
              activeIcon: Icon(Icons.menu_book_rounded),
              label: 'القرآن',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.auto_stories_outlined),
              activeIcon: Icon(Icons.auto_stories_rounded),
              label: 'الأذكار والأدعية',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.radio_outlined),
              activeIcon: Icon(Icons.radio_rounded),
              label: 'الإذاعة',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.note_alt_outlined),
              activeIcon: Icon(Icons.note_alt_rounded),
              label: 'الملاحظات',
            ),
          ],
        ),
      ),
    );
  }
}
