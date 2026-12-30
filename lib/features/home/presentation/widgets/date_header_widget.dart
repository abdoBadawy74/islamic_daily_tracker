import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/dual_calendar_dialog.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/settings/presentation/screens/settings_screen.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/statistics_screen.dart';

class DateHeaderWidget extends ConsumerWidget {
  const DateHeaderWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final settingsAsync = ref.watch(appSettingsProvider);
    final userName = settingsAsync.value?.userName ?? '';
    final isToday = AppDateUtils.isToday(selectedDate);
    final hijriOffset = ref.watch(hijriOffsetProvider);
    // Future days cannot be logged (#12).
    final canGoNext = !AppDateUtils.isFuture(
      AppDateUtils.addDays(selectedDate, 1),
    );

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primary],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 12,
        bottom: 20,
        left: 20,
        right: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Row: Greeting & Settings Icon
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName.isNotEmpty
                          ? 'السلام عليكم، $userName'
                          : 'السلام عليكم ورحمة الله',
                      style: const TextStyle(
                        color: AppColors.textOnPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const _RotatingInspirationText(),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: const ValueKey('home-open-stats'),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const StatisticsScreen(),
                        ),
                      );
                    },
                    icon: const FaIcon(
                      FontAwesomeIcons.chartSimple,
                      color: AppColors.textOnPrimary,
                      size: 19,
                    ),
                    tooltip: 'الإحصائيات',
                  ),
                  IconButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                    icon: const FaIcon(
                      FontAwesomeIcons.gear,
                      color: AppColors.textOnPrimary,
                      size: 20,
                    ),
                    tooltip: 'الإعدادات',
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Date Navigator Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Previous day. In RTL earlier dates lie to the right, so
                // the right-hand button points outward (→). FA icons are
                // not mirrored, so the arrow always matches its position.
                IconButton(
                  key: const ValueKey('date-prev'),
                  onPressed: () {
                    ref.read(selectedDateProvider.notifier).state =
                        AppDateUtils.addDays(selectedDate, -1);
                  },
                  icon: const FaIcon(
                    FontAwesomeIcons.chevronRight,
                    color: AppColors.textOnPrimary,
                    size: 18,
                  ),
                  tooltip: 'اليوم السابق',
                ),

                // Center Date Info (tap to open Dual Gregorian + Hijri Calendar)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final picked = await showDialog<DateTime>(
                        context: context,
                        builder: (_) => DualCalendarDialog(
                          initialDate: selectedDate,
                          hijriOffset: hijriOffset,
                        ),
                      );
                      if (picked != null && !AppDateUtils.isFuture(picked)) {
                        ref.read(selectedDateProvider.notifier).state =
                            AppDateUtils.getDateOnly(picked);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                AppDateUtils.getDayName(selectedDate),
                                style: const TextStyle(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              if (isToday)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.gold,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'اليوم',
                                    style: TextStyle(
                                      color: AppColors.primaryDark,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              FaIcon(
                                FontAwesomeIcons.calendarDays,
                                size: 13,
                                color: AppColors.goldLight.withValues(
                                  alpha: 0.9,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppDateUtils.formatHijriDate(
                              selectedDate,
                              offsetDays: hijriOffset,
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textOnPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            AppDateUtils.formatGregorianDate(selectedDate),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textOnPrimary.withValues(
                                alpha: 0.75,
                              ),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Next day: left-hand button pointing left (←); disabled
                // when it would be a future day.
                IconButton(
                  key: const ValueKey('date-next'),
                  onPressed: canGoNext
                      ? () {
                          ref.read(selectedDateProvider.notifier).state =
                              AppDateUtils.addDays(selectedDate, 1);
                        }
                      : null,
                  icon: FaIcon(
                    FontAwesomeIcons.chevronLeft,
                    color: canGoNext
                        ? AppColors.textOnPrimary
                        : AppColors.textOnPrimary.withValues(alpha: 0.3),
                    size: 18,
                  ),
                  tooltip: 'اليوم التالي',
                ),
              ],
            ),
          ),

          // Return to today button if not today
          if (!isToday) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                key: const ValueKey('date-today'),
                onPressed: () {
                  ref.read(selectedDateProvider.notifier).state =
                      AppDateUtils.getDateOnly(DateTime.now());
                },
                icon: const FaIcon(
                  FontAwesomeIcons.calendarDay,
                  size: 14,
                  color: AppColors.goldLight,
                ),
                label: const Text(
                  'العودة لليوم الحالي',
                  style: TextStyle(color: AppColors.goldLight, fontSize: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RotatingInspirationText extends StatefulWidget {
  const _RotatingInspirationText();

  @override
  State<_RotatingInspirationText> createState() =>
      _RotatingInspirationTextState();
}

class _RotatingInspirationTextState extends State<_RotatingInspirationText> {
  static const List<String> _quotes = [
    '«أَحَبُّ الْأَعْمَالِ إِلَى اللَّهِ أَدْوَمُهَا وَإِنْ قَلَّ»',
    '﴿فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي وَلَا تَكْفُرُونِ﴾',
    '﴿أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ﴾',
    '﴿وَقَالَ رَبُّكُمُ ادْعُونِي أَسْتَجِبْ لَكُمْ﴾',
    '«الدُّعَاءُ هُوَ الْعِبَادَةُ»',
    '«مَثَلُ الَّذِي يَذْكُرُ رَبَّهُ وَالَّذِي لَا يَذْكُرُ رَبَّهُ مَثَلُ الْحَيِّ وَالْمَيِّتِ»',
    '«لَا يَزَالُ لِسَانُكَ رَطْبًا مِنْ ذِكْرِ اللَّهِ»',
    '﴿وَإِذَا سَأَلَكَ عِبَادِي عَنِّي فَإِنِّي قَرِيبٌ أُجِيبُ دَعْوَةَ الدَّاعِ إِذَا دَعَانِ﴾',
    '«أَقْرَبُ مَا يَكُونُ الْعَبْدُ مِنْ رَبِّهِ وَهُوَ سَاجِدٌ فَأَكْثِرُوا الدُّعَاءَ»',
    '﴿وَاذْكُرْ رَبَّكَ فِي نَفْسِكَ تَضَرُّعًا وَخِيفَةً﴾',
    '«مَنْ صَلَّى عَلَيَّ صَلَاةً صَلَّى اللَّهُ عَلَيْهِ بِهَا عَشْرًا»',
  ];

  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 40), (_) {
      if (!mounted) return;
      setState(() {
        _index = (_index + 1) % _quotes.length;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Text(
        _quotes[_index],
        key: ValueKey<int>(_index),
        style: const TextStyle(
          color: AppColors.goldLight,
          fontSize: 12,
          fontStyle: FontStyle.italic,
          height: 1.4,
        ),
      ),
    );
  }
}
