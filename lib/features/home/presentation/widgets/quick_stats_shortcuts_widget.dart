import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/calendar_history_screen.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/statistics_screen.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/screens/worship_screen.dart';

/// Home entry points to statistics, day history and worship management.
class QuickStatsShortcutsWidget extends StatelessWidget {
  const QuickStatsShortcutsWidget({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _ShortcutTile(
                key: const ValueKey('home-shortcut-stats'),
                title: 'الإحصائيات',
                icon: FontAwesomeIcons.chartSimple,
                color: AppColors.primary,
                onTap: () => _open(context, const StatisticsScreen()),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ShortcutTile(
                key: const ValueKey('home-shortcut-history'),
                title: 'سجل الأيام',
                icon: FontAwesomeIcons.calendarDays,
                color: AppColors.emerald,
                onTap: () => _open(context, const CalendarHistoryScreen()),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ShortcutTile(
                key: const ValueKey('home-shortcut-worships'),
                title: 'إدارة العبادات',
                icon: FontAwesomeIcons.listCheck,
                color: AppColors.goldDark,
                onTap: () => _open(context, const WorshipScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final String title;
  final FaIconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ShortcutTile({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.beigeDark),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FaIcon(icon, color: color, size: 20),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
