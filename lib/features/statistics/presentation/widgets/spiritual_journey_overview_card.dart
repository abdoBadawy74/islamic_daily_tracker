import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/statistics/providers/statistics_providers.dart';

class SpiritualJourneyOverviewCard extends ConsumerWidget {
  const SpiritualJourneyOverviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(spiritualJourneyOverviewProvider);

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
      child: overviewAsync.when(
        data: (data) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Top 3 Journey Cards (Prayer, Quran, Tasbih) matching Screenshot 2
              Row(
                children: [
                  // Prayer card
                  Expanded(
                    child: _buildMetricCard(
                      title: 'الصلوات',
                      value: '${data.todayPrayersDone}/5',
                      percent: (data.todayPrayersDone / 5.0).clamp(0.0, 1.0),
                      color: AppColors.primary,
                      icon: FontAwesomeIcons.personPraying,
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Quran card
                  Expanded(
                    child: _buildMetricCard(
                      title: 'القرآن',
                      value: '${data.todayQuranPages} ربع',
                      percent: data.todayQuranTarget <= 0
                          ? 0.0
                          : (data.todayQuranPages / data.todayQuranTarget)
                                .clamp(0.0, 1.0),
                      color: AppColors.emerald,
                      icon: FontAwesomeIcons.bookQuran,
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Tasbih card
                  Expanded(
                    child: _buildMetricCard(
                      title: 'التسبيح',
                      value: '${data.todayTasbihCount}',
                      percent: (data.todayTasbihCount / 100.0).clamp(0.0, 1.0),
                      color: AppColors.goldDark,
                      icon: FontAwesomeIcons.fingerprint,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // 2. Overview Title
              const Text(
                'نظرة عامة على الالتزام',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),

              // 3. Four Progress Bars (Today, 7 Days, 30 Days, 90 Days) matching Screenshot 2
              _buildHorizontalBar('اليوم', data.todayPct, AppColors.primary),
              const SizedBox(height: 12),
              _buildHorizontalBar('7 أيام', data.weekPct, AppColors.primary),
              const SizedBox(height: 12),
              _buildHorizontalBar('30 يوم', data.monthPct, AppColors.primary),
              const SizedBox(height: 12),
              _buildHorizontalBar(
                '90 يوم',
                data.ninetyDaysPct,
                AppColors.primary,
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
            'تعذر حساب الإحصائيات، اسحب للأسفل لإعادة المحاولة',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required double percent,
    required Color color,
    required FaIconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          CircularPercentIndicator(
            radius: 22.0,
            lineWidth: 4.0,
            percent: percent,
            center: FaIcon(icon, color: color, size: 16),
            progressColor: color,
            backgroundColor: color.withValues(alpha: 0.2),
            circularStrokeCap: CircularStrokeCap.round,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalBar(String label, double percentage, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearPercentIndicator(
              lineHeight: 8.0,
              percent: (percentage / 100.0).clamp(0.0, 1.0),
              padding: EdgeInsets.zero,
              backgroundColor: color.withValues(alpha: 0.15),
              progressColor: color,
              barRadius: const Radius.circular(6),
            ),
          ),
        ),
        const SizedBox(width: 14),
        SizedBox(
          width: 42,
          child: Text(
            '${percentage.toInt()}%',
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
