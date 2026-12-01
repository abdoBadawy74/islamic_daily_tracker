import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/add_edit_worship_dialog.dart';

class FastingCategoryScreen extends ConsumerWidget {
  const FastingCategoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final fastingBadges = _getFastingBadges(selectedDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الصيام'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'إضافة عبادة',
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) =>
                    const AddEditWorshipDialog(initialCategory: 'fasting'),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hijri & Sunnah Fasting Status Banner
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE65100), Color(0xFFF57C00)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.nightlight_round,
                          color: Colors.white, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        AppDateUtils.formatHijriDate(selectedDate),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (fastingBadges.isEmpty)
                    Text(
                      '«مَنْ صَامَ يَوْمًا فِي سَبِيلِ اللَّهِ بَعَّدَ اللَّهُ وَجْهَهُ عَنِ النَّارِ سَبْعِينَ خَرِيفًا»',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: fastingBadges
                          .map(
                            (b) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '✨ $b',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),

            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: Text(
                'متابعة الصيام',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),

            // Fasting worship items: الاثنين والخميس - الأيام القمرية - الأيام الخاصة
            CategoryWorshipList(
              filter: (w) => w.category == 'fasting',
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  List<String> _getFastingBadges(DateTime date) {
    final badges = <String>[];
    if (date.weekday == DateTime.monday) badges.add('اليوم الاثنين');
    if (date.weekday == DateTime.thursday) badges.add('اليوم الخميس');

    final hijri = HijriCalendar.fromDate(date);
    if (hijri.hMonth != 9 &&
        (hijri.hDay == 13 || hijri.hDay == 14 || hijri.hDay == 15)) {
      badges.add('الأيام القمرية (${hijri.hDay})');
    }

    final special = NotificationService.getSpecialFastingOccasion(date);
    if (special != null) badges.add(special);
    return badges;
  }
}
