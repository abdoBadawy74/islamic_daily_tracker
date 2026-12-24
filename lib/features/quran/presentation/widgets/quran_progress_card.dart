import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/screens/quran_history_screen.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/screens/quran_screen.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/log_reading_dialog.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/mushaf_sheets.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';

/// Daily wird card on the Quran tab: today's quarters vs. target, the last
/// reading position (tap to continue reading) and the quick log button.
class QuranProgressCard extends ConsumerWidget {
  const QuranProgressCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayProgressAsync = ref.watch(todayQuranProgressProvider);
    final totalPagesAsync = ref.watch(totalPagesReadProvider);

    return todayProgressAsync.when(
      data: (progress) {
        final pct = (progress.completionPercentage / 100.0).clamp(0.0, 1.0);
        final done = pct >= 1.0;
        final totalPages = totalPagesAsync.value ?? 0;
        final lastSurahNumber = progress.surahNumber;
        final lastName = progress.lastSurahName;

        return AppCard(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const FaIcon(
                      FontAwesomeIcons.bookQuran,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'الورد اليومي للقرآن',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${toArabicDigits(progress.pagesRead)} من ${toArabicDigits(progress.dailyTarget)} ربع اليوم',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('quran_history'),
                    icon: const FaIcon(
                      FontAwesomeIcons.clockRotateLeft,
                      color: AppColors.primary,
                      size: 18,
                    ),
                    tooltip: 'سجل القراءة السابق',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const QuranHistoryScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: LinearPercentIndicator(
                      lineHeight: 10.0,
                      percent: pct,
                      padding: EdgeInsets.zero,
                      animation: true,
                      animationDuration: 250,
                      animateFromLastPercent: true,
                      backgroundColor: AppColors.beigeDark.withValues(
                        alpha: 0.5,
                      ),
                      progressColor: done
                          ? AppColors.emerald
                          : AppColors.primary,
                      barRadius: const Radius.circular(8),
                      isRTL: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (done)
                    const FaIcon(
                      FontAwesomeIcons.solidCircleCheck,
                      size: 18,
                      color: AppColors.emerald,
                    )
                  else
                    Text(
                      '${toArabicDigits(progress.completionPercentage.toInt())}٪',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.goldDark,
                      ),
                    ),
                ],
              ),
              if (lastName != null) ...[
                const SizedBox(height: 12),
                Material(
                  color: AppColors.gold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const ValueKey('quran_continue_reading'),
                    onTap: () {
                      final surah = QuranData.surahs.firstWhere(
                        (s) => s.number == lastSurahNumber,
                        orElse: () => QuranData.surahs.firstWhere(
                          (s) => s.nameArabic == lastName,
                          orElse: () => QuranData.surahs.first,
                        ),
                      );
                      openMushafAt(
                        context,
                        MushafPosition(
                          surah.startPage,
                          surahNumber: surah.number,
                          ayahNumber: progress.ayahNumber ?? 1,
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.bookOpenReader,
                            size: 16,
                            color: AppColors.goldDark,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'آخر موضع: سورة $lastName${progress.ayahNumber != null ? ' • آية ${toArabicDigits(progress.ayahNumber!)}' : ''}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.goldDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'متابعة',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const FaIcon(
                            FontAwesomeIcons.chevronLeft,
                            size: 11,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.chartSimple,
                        size: 13,
                        color: AppColors.textLight,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'إجمالي ما قرأت: ${toArabicDigits(totalPages)} ربع',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  FilledButton.icon(
                    key: const ValueKey('quran_log_reading'),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => const LogReadingDialog(),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const FaIcon(
                      FontAwesomeIcons.plus,
                      size: 14,
                      color: AppColors.textOnPrimary,
                    ),
                    label: const Text(
                      'تسجيل قراءة',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textOnPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Center(child: Text('تعذر تحميل الورد اليومي: $err')),
      ),
    );
  }
}
