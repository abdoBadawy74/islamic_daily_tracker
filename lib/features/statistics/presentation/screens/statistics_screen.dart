import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/calendar_history_screen.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/widgets/prayer_habit_grid.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/widgets/prayer_stats_chart.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/widgets/spiritual_journey_overview_card.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/widgets/worship_stats_card.dart';
import 'package:islamic_daily_tracker/features/statistics/providers/statistics_providers.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPeriod = ref.watch(statsPeriodProvider);
    final prayerStatsAsync = ref.watch(prayerStatsProvider);
    final worshipStatsAsync = ref.watch(overallWorshipStatsProvider);

    final periods = [
      {'period': StatsPeriod.today, 'label': 'اليوم'},
      {'period': StatsPeriod.week, 'label': 'آخر 7 أيام'},
      {'period': StatsPeriod.month, 'label': 'آخر 30 يوم'},
      {'period': StatsPeriod.custom, 'label': 'فترة مخصصة'},
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإحصائيات'),
        actions: [
          IconButton(
            key: const ValueKey('stats-open-history'),
            icon: const FaIcon(FontAwesomeIcons.calendarDays, size: 20),
            tooltip: 'التقويم وسجل الأيام',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CalendarHistoryScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(prayerStatsProvider);
          ref.invalidate(overallWorshipStatsProvider);
          ref.invalidate(last7DaysPrayerGridProvider);
          ref.invalidate(spiritualJourneyOverviewProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Spiritual Journey Overview Card (matching Screenshot 2)
              const SpiritualJourneyOverviewCard(),

              // 2. 7-Day Prayer Habit Grid (matching Screenshot 2)
              const PrayerHabitGrid(),

              const SizedBox(height: 12),

              // Period Selector Section Header
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'التحليل التفصيلي للعبادات',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      switch (selectedPeriod) {
                        StatsPeriod.today => 'اليوم',
                        StatsPeriod.week => 'آخر 7 أيام',
                        StatsPeriod.month => 'آخر 30 يوم',
                        StatsPeriod.custom => 'فترة مخصصة',
                      },
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Period Selector Row Chips
              SizedBox(
                height: 56,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  scrollDirection: Axis.horizontal,
                  itemCount: periods.length,
                  itemBuilder: (context, index) {
                    final item = periods[index];
                    final p = item['period'] as StatsPeriod;
                    final isSelected = selectedPeriod == p;

                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        key: ValueKey('stats-period-${p.name}'),
                        label: Text(item['label'] as String),
                        selected: isSelected,
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.cardBg,
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.beigeDark,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        labelStyle: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.w500,
                          fontSize: 13,
                        ),
                        onSelected: (selected) async {
                          if (selected) {
                            if (p == StatsPeriod.custom) {
                              final picked = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now(),
                                builder: (context, child) {
                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: const ColorScheme.light(
                                        primary: AppColors.primary,
                                        onPrimary: Colors.white,
                                        surface: AppColors.surface,
                                      ),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (picked != null) {
                                ref
                                        .read(customDateRangeProvider.notifier)
                                        .state =
                                    picked;
                                ref.read(statsPeriodProvider.notifier).state =
                                    p;
                              }
                            } else {
                              ref.read(statsPeriodProvider.notifier).state = p;
                            }
                          }
                        },
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 8),

              // Prayer Stats Card (with Pie Chart)
              prayerStatsAsync.when(
                data: (stats) => PrayerStatsChart(stats: stats),
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (_, _) => const _StatsError(),
              ),

              // Worship Stats (Consistency rankings, Quran, Dhikr totals)
              worshipStatsAsync.when(
                data: (stats) => WorshipStatsCard(stats: stats),
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (_, _) => const _StatsError(),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsError extends StatelessWidget {
  const _StatsError();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'تعذر حساب الإحصائيات، اسحب للأسفل لإعادة المحاولة',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
      ),
    );
  }
}
