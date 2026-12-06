import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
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

            const SizedBox(height: 8),

            // Fasting worship items filtered to their respective calendar day/week
            CategoryWorshipList(
              emptyTitle: 'لا يوجد صيام مسنون محدد لهذا اليوم',
              filter: (w) {
                if (w.category != 'fasting') return false;
                return shouldShowFastingWorship(w.name, selectedDate);
              },
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  static bool shouldShowFastingWorship(String name, DateTime date) {
    final hijri = HijriCalendar.fromDate(date);
    if (name.contains('الاثنين')) {
      return date.weekday == DateTime.monday;
    }
    if (name.contains('الخميس')) {
      return date.weekday == DateTime.thursday;
    }
    if (name.contains('القمرية')) {
      return hijri.hMonth != 9 && hijri.hDay >= 11 && hijri.hDay <= 16;
    }
    if (name.contains('الخاصة')) {
      if (NotificationService.getSpecialFastingOccasion(date) != null) {
        return true;
      }
      // Show during the week of Ashura (Muharram 7-12), Dhul-Hijjah (1-10), Shawwal (1-10)
      if (hijri.hMonth == 1 && hijri.hDay >= 7 && hijri.hDay <= 12) return true;
      if (hijri.hMonth == 12 && hijri.hDay >= 1 && hijri.hDay <= 10) return true;
      if (hijri.hMonth == 10 && hijri.hDay >= 1 && hijri.hDay <= 10) return true;
      return false;
    }
    return true;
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
