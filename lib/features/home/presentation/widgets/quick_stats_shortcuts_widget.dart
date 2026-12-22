import 'package:flutter/material.dart';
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: _ShortcutTile(
              title: 'الإحصائيات',
              icon: Icons.insights_rounded,
              color: AppColors.primary,
              onTap: () => _open(context, const StatisticsScreen()),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _ShortcutTile(
              title: 'سجل الأيام',
              icon: Icons.calendar_month_rounded,
              color: AppColors.emerald,
              onTap: () => _open(context, const CalendarHistoryScreen()),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _ShortcutTile(
              title: 'إدارة العبادات',
              icon: Icons.checklist_rtl_rounded,
              color: AppColors.goldDark,
              onTap: () => _open(context, const WorshipScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ShortcutTile({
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
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
