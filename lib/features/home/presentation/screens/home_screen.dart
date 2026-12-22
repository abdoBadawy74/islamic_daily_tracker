import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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

    final prayerExtra = _countDone(
      worships,
      records,
      (w) => w.category == 'prayer',
    );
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
      (w) => !const [
        'prayer',
        'fasting',
        'quran',
        'azkar',
        'dua',
        'dhikr',
      ].contains(w.category),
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

              // The five fard prayers (#3): tap a prayer to pick its status.
              const PrayerTrackerWidget(),

              // Statistics / history / worship management entry points (#3).
              const QuickStatsShortcutsWidget(),

              const Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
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
                child: Column(
                  children: [
                    _CategoryRow(
                      children: [
                        _MainCategoryCard(
                          key: const ValueKey('home-category-prayer'),
                          title: 'الصلاة',
                          subtitle: 'الجماعة والصف الأول والسنن',
                          icon: FontAwesomeIcons.personPraying,
                          color: AppColors.primary,
                          progress: prayerExtra,
                          onTap: () =>
                              _open(context, const PrayerCategoryScreen()),
                        ),
                        _MainCategoryCard(
                          key: const ValueKey('home-category-quran'),
                          title: 'القرآن والذكر والدعاء',
                          subtitle: 'الورد والأذكار والمسبحة',
                          icon: FontAwesomeIcons.bookQuran,
                          color: AppColors.emerald,
                          progress: quranDhikrCount,
                          onTap: () =>
                              _open(context, const QuranDhikrCategoryScreen()),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _CategoryRow(
                      children: [
                        _MainCategoryCard(
                          key: const ValueKey('home-category-fasting'),
                          title: 'الصيام',
                          subtitle: 'الاثنين والخميس والقمرية',
                          icon: FontAwesomeIcons.moon,
                          color: _fastingColor,
                          progress: fastingCount,
                          onTap: () =>
                              _open(context, const FastingCategoryScreen()),
                        ),
                        _MainCategoryCard(
                          key: const ValueKey('home-category-other'),
                          title: 'عبادات أخرى',
                          subtitle: 'الصدقة والتوبة والمحاسبة',
                          icon: FontAwesomeIcons.handHoldingHeart,
                          color: AppColors.goldDark,
                          progress: otherCount,
                          onTap: () => _open(
                            context,
                            const OtherWorshipsCategoryScreen(),
                          ),
                        ),
                      ],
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

  static const Color _fastingColor = Color(0xFFE65100);

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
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

/// Two equal-height cards side by side (heights follow the content, so
/// nothing overflows at large text sizes).
class _CategoryRow extends StatelessWidget {
  final List<Widget> children;
  const _CategoryRow({required this.children});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: children[0]),
          const SizedBox(width: 12),
          Expanded(child: children[1]),
        ],
      ),
    );
  }
}

class _MainCategoryCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final FaIconData icon;
  final Color color;
  final (int, int) progress;
  final VoidCallback onTap;

  const _MainCategoryCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (done, total) = progress;
    final ratio = total == 0 ? 0.0 : done / total;
    return Material(
      color: AppColors.cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: FaIcon(icon, color: color, size: 20),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.topEnd,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$done / $total',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 4,
                  backgroundColor: color.withValues(alpha: 0.12),
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
