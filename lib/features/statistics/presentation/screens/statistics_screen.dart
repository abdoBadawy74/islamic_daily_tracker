import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/calendar_history_screen.dart';
import 'package:islamic_daily_tracker/features/statistics/providers/statistics_providers.dart';

/// Clean, text-first statistics screen grouped into 3 tiers:
/// - عبادات مميزة (>= 75%)
/// - عبادات متوسطة (40% - 74%)
/// - عبادات ضعيفة (< 40%)
class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPeriod = ref.watch(statsPeriodProvider);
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
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            // Period selector chips
            SizedBox(
              height: 52,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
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
                        color:
                            isSelected ? Colors.white : AppColors.textPrimary,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 13,
                      ),
                      onSelected: (selected) async {
                        if (!selected) return;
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
                            ref.read(customDateRangeProvider.notifier).state =
                                picked;
                            ref.read(statsPeriodProvider.notifier).state = p;
                          }
                        } else {
                          ref.read(statsPeriodProvider.notifier).state = p;
                        }
                      },
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 8),

            worshipStatsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'تعذّر تحميل الإحصائيات: $err',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.error),
                ),
              ),
              data: (stats) {
                final items = stats.allCommitments
                    .where((i) => i.worship.category != 'quran')
                    .toList();

                final excellent = items
                    .where((i) => i.commitmentPercentage >= 75)
                    .toList();
                final average = items
                    .where(
                      (i) =>
                          i.commitmentPercentage >= 40 &&
                          i.commitmentPercentage < 75,
                    )
                    .toList();
                final weak = items
                    .where((i) => i.commitmentPercentage < 40)
                    .toList();

                if (items.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24, vertical: 48),
                    child: Text(
                      'لا توجد بيانات مسجّلة لهذه الفترة بعد.\nابدأ بتسجيل عباداتك اليومية لتظهر هنا مصنّفة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.7,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatsTierSection(
                      title: 'عبادات مميزة',
                      subtitle: 'التزام 75% فأكثر',
                      color: AppColors.emerald,
                      items: excellent,
                      emptyText: 'لا توجد عبادات في هذه الفئة حاليًا',
                    ),
                    _StatsTierSection(
                      title: 'عبادات متوسطة',
                      subtitle: 'التزام من 40% إلى 74%',
                      color: AppColors.goldDark,
                      items: average,
                      emptyText: 'لا توجد عبادات في هذه الفئة حاليًا',
                    ),
                    _StatsTierSection(
                      title: 'عبادات ضعيفة',
                      subtitle: 'التزام أقل من 40%',
                      color: AppColors.error,
                      items: weak,
                      emptyText: 'أحسنت! لا توجد عبادات ضعيفة في هذه الفترة',
                    ),
                    const SizedBox(height: 24),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsTierSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final List<WorshipCommitmentItem> items;
  final String emptyText;

  const _StatsTierSection({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.items,
    required this.emptyText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(13),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${items.length}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Text(
                emptyText,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                color: AppColors.beigeDark.withValues(alpha: 0.5),
              ),
              itemBuilder: (_, index) {
                final item = items[index];
                final pct = item.commitmentPercentage.round();
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.worship.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        '${item.daysCompleted} / ${item.totalDaysRecorded} يوم',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '$pct%',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
