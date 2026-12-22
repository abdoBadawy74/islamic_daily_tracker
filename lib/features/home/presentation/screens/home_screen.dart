import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/fasting_category_screen.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/other_worships_category_screen.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/prayer_category_screen.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/quran_dhikr_category_screen.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/date_header_widget.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/prayer_times_banner_widget.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/prayer_tracker_widget.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/quick_stats_shortcuts_widget.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worships = ref.watch(activeWorshipsProvider).value ?? [];
    final records = ref.watch(dailyRecordsProvider).value ?? [];

    final prayerExtra = _countDone(worships, records, (w) => w.category == 'prayer');
    final quranDhikrCount = _countDone(
      worships,
      records,
      (w) => const ['quran', 'azkar', 'dua', 'dhikr'].contains(w.category),
    );
    final selectedDate = ref.watch(selectedDateProvider);
    final hijriOffset = ref.watch(hijriOffsetProvider);
    final isSpecial = ref.watch(specialFastingDayProvider);
    final fastingCount = _countDone(
      worships,
      records,
      (w) =>
          w.category == 'fasting' &&
          WorshipSchedule.visibleInFastingScreen(
            w,
            selectedDate,
            hijriOffset: hijriOffset,
            isSpecialFastingDay: isSpecial,
          ),
    );
    final otherCount = _countDone(
      worships,
      records,
      (w) => !const ['prayer', 'fasting', 'quran', 'azkar', 'dua', 'dhikr']
          .contains(w.category),
    );

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dailyPrayersProvider);
          ref.invalidate(activeWorshipsProvider);
          ref.invalidate(dailyRecordsProvider);
          ref.invalidate(appSettingsProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with Hijri/Gregorian date and navigation
              const DateHeaderWidget(),

              const SizedBox(height: 8),

              // Prayers & Shuruq times banner
              const PrayerTimesBannerWidget(),

              // The five fard prayers (#3): tap to cycle the status.
              const PrayerTrackerWidget(),

              // Statistics / history / worship management entry points (#3).
              const QuickStatsShortcutsWidget(),

              const Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 10),
                child: Text(
                  'أقسام العبادات',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.count(
                  // Without an explicit padding the grid inherits the
                  // MediaQuery top inset, which caused a large empty gap.
                  padding: EdgeInsets.zero,
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.98,
                  children: [
                    _MainCategoryCard(
                      title: 'الصلاة',
                      subtitle: 'الجماعة والصف الأول والسنن',
                      icon: Icons.mosque_rounded,
                      color: AppColors.primary,
                      progressLabel: '${prayerExtra.$1} / ${prayerExtra.$2}',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PrayerCategoryScreen(),
                        ),
                      ),
                    ),
                    _MainCategoryCard(
                      title: 'القرآن والذكر والدعاء',
                      subtitle: 'الورد والأذكار والمسبحة',
                      icon: Icons.menu_book_rounded,
                      color: AppColors.emerald,
                      progressLabel:
                          '${quranDhikrCount.$1} / ${quranDhikrCount.$2}',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const QuranDhikrCategoryScreen(),
                        ),
                      ),
                    ),
                    _MainCategoryCard(
                      title: 'الصيام',
                      subtitle: 'الاثنين والخميس والقمرية',
                      icon: Icons.nightlight_round,
                      color: const Color(0xFFE65100),
                      progressLabel: '${fastingCount.$1} / ${fastingCount.$2}',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FastingCategoryScreen(),
                        ),
                      ),
                    ),
                    _MainCategoryCard(
                      title: 'عبادات أخرى',
                      subtitle: 'الصدقة والتوبة والمحاسبة',
                      icon: Icons.volunteer_activism_rounded,
                      color: AppColors.goldDark,
                      progressLabel: '${otherCount.$1} / ${otherCount.$2}',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const OtherWorshipsCategoryScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  (int, int) _countDone(
    List<WorshipModel> worships,
    List<DailyRecord> records,
    bool Function(WorshipModel) filter,
  ) {
    final items = worships.where(filter).toList();
    int done = 0;
    for (final w in items) {
      final rec = records.cast<DailyRecord?>().firstWhere(
            (r) => r?.worshipId == w.id,
            orElse: () => null,
          );
      if (WorshipGoal.isMet(w, rec)) done++;
    }
    return (done, items.length);
  }
}

class _MainCategoryCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String progressLabel;
  final VoidCallback onTap;

  const _MainCategoryCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.progressLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      shadowColor: color.withValues(alpha: 0.16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.18), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: color, size: 28),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      progressLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
