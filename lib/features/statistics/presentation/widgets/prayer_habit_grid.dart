import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/data/models/prayer_status.dart';
import 'package:islamic_daily_tracker/features/statistics/providers/statistics_providers.dart';

const Color _lateColor = Color(0xFFE08600);

class PrayerHabitGrid extends ConsumerWidget {
  const PrayerHabitGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gridAsync = ref.watch(last7DaysPrayerGridProvider);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.beigeDark.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'سجل الصلوات لآخر 7 أيام',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'أسبوعي',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          gridAsync.when(
            data: (days) {
              final prayerKeys = [
                {'name': 'فجر', 'key': 'الفجر'},
                {'name': 'ظهر', 'key': 'الظهر'},
                {'name': 'عصر', 'key': 'العصر'},
                {'name': 'مغرب', 'key': 'المغرب'},
                {'name': 'عشاء', 'key': 'العشاء'},
              ];

              return Column(
                children: [
                  // Column Headers Row
                  Row(
                    children: [
                      const SizedBox(width: 58), // Width of day label column
                      ...prayerKeys.map((p) {
                        return Expanded(
                          child: Center(
                            child: Text(
                              p['name']!,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Day Rows
                  ...days.map((day) {
                    final isToday = day.isToday;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          // Day Label
                          SizedBox(
                            width: 58,
                            child: Text(
                              day.dayNameAr,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isToday
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isToday
                                    ? AppColors.primary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),

                          // 5 Prayer Cells
                          ...prayerKeys.map((pk) {
                            final state = day.prayers[pk['key']];
                            return Expanded(
                              child: _buildPrayerCell(state, isToday),
                            );
                          }),
                        ],
                      ),
                    );
                  }),

                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 12),

                  // Legend (matching screenshot 2)
                  const Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      _LegendItem(
                        color: AppColors.primary,
                        icon: FontAwesomeIcons.check,
                        label: 'في وقتها',
                      ),
                      _LegendItem(
                        color: _lateColor,
                        icon: FontAwesomeIcons.clock,
                        label: 'قضاء/تأخير',
                      ),
                      _LegendItem(
                        color: AppColors.error,
                        icon: FontAwesomeIcons.xmark,
                        label: 'فائتة',
                      ),
                      _LegendItem(
                        color: AppColors.beigeDark,
                        icon: null,
                        label: 'لم تُسجّل',
                      ),
                    ],
                  ),
                ],
              );
            },
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (_, _) => const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'تعذر تحميل سجل الصلوات',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerCell(PrayerState? state, bool isToday) {
    Color bg;
    Widget child;
    Border? border;

    switch (state) {
      case PrayerState.onTime:
        bg = AppColors.primary;
        child = const FaIcon(
          FontAwesomeIcons.check,
          color: Colors.white,
          size: 13,
        );
        break;
      case PrayerState.late_:
        bg = _lateColor;
        child = const FaIcon(
          FontAwesomeIcons.clock,
          color: Colors.white,
          size: 12,
        );
        break;
      case PrayerState.missed:
        bg = AppColors.error;
        child = const FaIcon(
          FontAwesomeIcons.xmark,
          color: Colors.white,
          size: 13,
        );
        break;
      case PrayerState.notRecorded:
      case null:
        if (isToday) {
          bg = AppColors.primary.withValues(alpha: 0.06);
          border = Border.all(
            color: AppColors.primary.withValues(alpha: 0.5),
            width: 1.5,
          );
          child = const SizedBox.shrink();
        } else {
          bg = AppColors.beigeLight;
          border = Border.all(color: AppColors.beigeDark, width: 1);
          child = const SizedBox.shrink();
        }
        break;
    }

    return Container(
      key: ValueKey('habit-${state?.name ?? 'none'}${isToday ? '-today' : ''}'),
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: border,
      ),
      child: Center(child: child),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final FaIconData? icon;
  final String label;

  const _LegendItem({
    required this.color,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: icon != null
              ? Center(child: FaIcon(icon, size: 8, color: Colors.white))
              : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
