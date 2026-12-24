import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';

class FastingCategoryScreen extends ConsumerWidget {
  const FastingCategoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final hijriOffset = ref.watch(hijriOffsetProvider);
    final isSpecial = ref.watch(specialFastingDayProvider);
    final fastingBadges = _getFastingBadges(selectedDate, hijriOffset);

    final hijri = AppDateUtils.hijriOf(selectedDate, offsetDays: hijriOffset);
    final forbidden = WorshipSchedule.forbiddenReason(hijri.hMonth, hijri.hDay);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الصيام'),
        actions: const [AddWorshipAction(category: 'fasting')],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hijri date & what can be fasted today.
            Container(
              key: const ValueKey('fasting-day-banner'),
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _fastingColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _fastingColor.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _fastingColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const FaIcon(
                          FontAwesomeIcons.moon,
                          color: _fastingColor,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          AppDateUtils.formatHijriDate(
                            selectedDate,
                            offsetDays: hijriOffset,
                          ),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (forbidden != null)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: FaIcon(
                            FontAwesomeIcons.ban,
                            size: 14,
                            color: AppColors.error,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$forbidden: لا يُشرع الصيام في هذا اليوم',
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    )
                  else if (fastingBadges.isEmpty)
                    const Text(
                      '«مَنْ صَامَ يَوْمًا فِي سَبِيلِ اللَّهِ بَعَّدَ اللَّهُ وَجْهَهُ عَنِ النَّارِ سَبْعِينَ خَرِيفًا»',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.6,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final b in fastingBadges)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _fastingColor.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const FaIcon(
                                  FontAwesomeIcons.star,
                                  size: 11,
                                  color: _fastingColor,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    b,
                                    style: const TextStyle(
                                      color: _fastingColorDark,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),

            // Fasting worship items filtered to their respective calendar day/week
            CategoryWorshipList(
              addCategory: forbidden == null ? 'fasting' : null,
              emptyTitle: forbidden != null
                  ? 'لا صيام في هذا اليوم'
                  : 'لا يوجد صيام مسنون محدد لهذا اليوم',
              emptySubtitle: forbidden != null ? 'تقبّل الله منا ومنكم' : 'صيام الاثنين والخميس يظهر في يومه، والأيام القمرية أيام ١٣ و١٤ و١٥ من الشهر الهجري',
              filter: (w) {
                if (w.category != 'fasting') return false;
                return WorshipSchedule.visibleInFastingScreen(
                  w,
                  selectedDate,
                  hijriOffset: hijriOffset,
                  isSpecialFastingDay: isSpecial,
                );
              },
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  static const Color _fastingColor = Color(0xFFE65100);
  static const Color _fastingColorDark = Color(0xFFBF360C);

  List<String> _getFastingBadges(DateTime date, int hijriOffset) {
    final hijri = AppDateUtils.hijriOf(date, offsetDays: hijriOffset);
    if (WorshipSchedule.forbiddenReason(hijri.hMonth, hijri.hDay) != null) {
      return const [];
    }
    if (hijri.hMonth == 9) return const ['صيام شهر رمضان'];

    final badges = <String>[];
    if (date.weekday == DateTime.monday) badges.add('اليوم الاثنين');
    if (date.weekday == DateTime.thursday) badges.add('اليوم الخميس');
    if (hijri.hDay == 13 || hijri.hDay == 14 || hijri.hDay == 15) {
      badges.add('الأيام القمرية (${hijri.hDay})');
    }

    final special = NotificationService.getSpecialFastingOccasion(
      AppDateUtils.addDays(date, hijriOffset),
    );
    if (special != null) badges.add(special);
    return badges;
  }
}
