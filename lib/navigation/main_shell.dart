import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/statistics_screen.dart';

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
    StatisticsScreen(),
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
    if (!status.notifications) {
      missing.add('• الإشعارات (لتنبيهات الصلاة والأذان)');
    }
    if (!status.location) {
      missing.add('• الموقع الجغرافي (لحساب مواقيت الصلاة بدقة)');
    }
    if (!status.exactAlarm) {
      missing.add('• المنبه الدقيق (لتشغيل الأذان في موعده)');
    }
    if (!status.batteryUnrestricted) {
      missing.add('• إلغاء تقييد البطارية (لاستمرار التنبيهات في الخلفية)');
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            FaIcon(
              FontAwesomeIcons.shieldHalved,
              color: AppColors.primary,
              size: 20,
            ),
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
              final current = await ref
                  .read(settingsRepositoryProvider)
                  .getSettings();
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
      body: IndexedStack(index: currentIndex, children: _screens),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.cardBg,
          border: Border(top: BorderSide(color: AppColors.beigeDark)),
        ),
        child: BottomNavigationBar(
          key: const ValueKey('main-bottom-nav'),
          currentIndex: currentIndex,
          onTap: (index) =>
              ref.read(bottomNavIndexProvider.notifier).state = index,
          type: BottomNavigationBarType.fixed,
          backgroundColor: AppColors.cardBg,
          elevation: 0,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textSecondary,
          selectedFontSize: 11,
          unselectedFontSize: 10,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
          items: [
            _navItem(FontAwesomeIcons.house, 'الرئيسية'),
            _navItem(FontAwesomeIcons.bookQuran, 'القرآن'),
            _navItem(FontAwesomeIcons.handsPraying, 'الأذكار'),
            _navItem(FontAwesomeIcons.towerBroadcast, 'الإذاعة'),
            _navItem(FontAwesomeIcons.noteSticky, 'الملاحظات'),
            _navItem(FontAwesomeIcons.chartSimple, 'الإحصائيات'),
          ],
        ),
      ),
    );
  }

  static BottomNavigationBarItem _navItem(FaIconData icon, String label) {
    Widget build(bool active) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? AppColors.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: FaIcon(icon, size: 18),
      ),
    );
    return BottomNavigationBarItem(
      icon: build(false),
      activeIcon: build(true),
      label: label,
      tooltip: label,
    );
  }
}
