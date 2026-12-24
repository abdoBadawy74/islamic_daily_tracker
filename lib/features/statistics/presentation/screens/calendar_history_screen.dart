import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/prayer_status.dart';
import 'package:islamic_daily_tracker/data/models/quran_progress.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/prayer_tracker_widget.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';

final historySelectedDateProvider = StateProvider.autoDispose<DateTime>((ref) {
  return AppDateUtils.getDateOnly(DateTime.now());
});

final historyDatePrayersProvider = FutureProvider.autoDispose
    .family<List<PrayerStatus>, DateTime>((ref, date) async {
      final repo = ref.watch(prayerRepositoryProvider);
      final existing = await repo.getPrayersByDate(date);
      return AppConstants.prayerNames.map((name) {
        return existing.firstWhere(
          (p) => p.prayerName == name,
          orElse: () => PrayerStatus(
            id: '',
            prayerName: name,
            state: PrayerState.notRecorded,
            date: date,
          ),
        );
      }).toList();
    });

final historyDateRecordsProvider = FutureProvider.autoDispose
    .family<List<DailyRecord>, DateTime>((ref, date) async {
      final repo = ref.watch(worshipRepositoryProvider);
      return repo.getRecordsByDate(date);
    });

/// Worships shown in the history list. Cached in a provider instead of
/// creating a new Future on every build (#17).
final historyWorshipsProvider = FutureProvider.autoDispose<List<WorshipModel>>((
  ref,
) async {
  final repo = ref.watch(worshipRepositoryProvider);
  final settings = await ref.watch(appSettingsProvider.future);
  return repo.getAllWorships(
    includeInactive: false,
    includeRamadan: settings.isRamadanMode,
  );
});

final historyDateQuranProvider = FutureProvider.autoDispose
    .family<QuranProgress?, DateTime>((ref, date) async {
      final repo = ref.watch(quranRepositoryProvider);
      return repo.getProgressByDate(date);
    });

class CalendarHistoryScreen extends ConsumerWidget {
  const CalendarHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(historySelectedDateProvider);
    final prayersAsync = ref.watch(historyDatePrayersProvider(selectedDate));
    final recordsAsync = ref.watch(historyDateRecordsProvider(selectedDate));
    final quranAsync = ref.watch(historyDateQuranProvider(selectedDate));
    final worshipsAsync = ref.watch(historyWorshipsProvider);
    final hijriOffset = ref.watch(hijriOffsetProvider);
    final isSpecial = ref.watch(specialFastingDayProvider);
    final atLatestDay = AppDateUtils.isFuture(
      AppDateUtils.addDays(selectedDate, 1),
    );

    void setDate(DateTime d) =>
        ref.read(historySelectedDateProvider.notifier).state = d;

    return Scaffold(
      appBar: AppBar(
        title: const Text('سجل الأيام والتقويم'),
        actions: [
          IconButton(
            key: const ValueKey('history-pick-date'),
            icon: const FaIcon(FontAwesomeIcons.calendarDays, size: 20),
            tooltip: 'اختر تاريخًا معينًا',
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selectedDate,
                firstDate: DateTime(2020),
                lastDate: AppDateUtils.getDateOnly(DateTime.now()),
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
              if (picked != null) setDate(AppDateUtils.getDateOnly(picked));
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Date switcher (RTL: previous day on the right, pointing →).
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('history-prev'),
                    onPressed: () =>
                        setDate(AppDateUtils.addDays(selectedDate, -1)),
                    tooltip: 'اليوم السابق',
                    icon: const FaIcon(
                      FontAwesomeIcons.chevronRight,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          AppDateUtils.getDayName(selectedDate),
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppDateUtils.formatHijriDate(
                            selectedDate,
                            offsetDays: hijriOffset,
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          AppDateUtils.formatGregorianDate(selectedDate),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('history-next'),
                    // Future days cannot be logged (#12).
                    onPressed: atLatestDay
                        ? null
                        : () => setDate(AppDateUtils.addDays(selectedDate, 1)),
                    tooltip: 'اليوم التالي',
                    icon: FaIcon(
                      FontAwesomeIcons.chevronLeft,
                      color: atLatestDay ? Colors.white30 : Colors.white,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),

            // Prayers on this day
            _Section(
              icon: FontAwesomeIcons.personPraying,
              title: 'الصلوات في هذا اليوم',
              child: prayersAsync.when(
                data: (prayers) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final p in prayers)
                      Expanded(child: _HistoryPrayer(prayer: p)),
                  ],
                ),
                loading: () => const _SectionLoading(),
                error: (_, _) => const _SectionMessage('تعذر تحميل الصلوات'),
              ),
            ),

            // Quran on this day
            _Section(
              icon: FontAwesomeIcons.bookQuran,
              title: 'ورد القرآن الكريم',
              child: quranAsync.when(
                data: (quran) {
                  if (quran == null || quran.pagesRead == 0) {
                    return const _SectionMessage(
                      'لم يتم تسجيل قراءة قرآن في هذا اليوم',
                    );
                  }
                  return Text(
                    'تمت قراءة ${quran.pagesRead} ربع من أصل ${quran.dailyTarget} مستهدفة'
                    '${quran.lastSurahName != null ? ' (سورة ${quran.lastSurahName})' : ''}',
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  );
                },
                loading: () => const _SectionLoading(),
                error: (_, _) => const _SectionMessage('تعذر تحميل الورد'),
              ),
            ),

            // Worship records on this day
            _Section(
              icon: FontAwesomeIcons.listCheck,
              title: 'سجل العبادات المنفذة',
              child: worshipsAsync.when(
                loading: () => const _SectionLoading(),
                error: (_, _) => const _SectionMessage('تعذر تحميل العبادات'),
                data: (worships) => recordsAsync.when(
                  loading: () => const _SectionLoading(),
                  error: (_, _) => const _SectionMessage('تعذر تحميل السجل'),
                  data: (records) {
                    DailyRecord? recOf(WorshipModel w) {
                      for (final r in records) {
                        if (r.worshipId == w.id) return r;
                      }
                      return null;
                    }

                    // Worships whose rule applies that day (or were logged).
                    // Ignores created_at like the home progress, so both
                    // screens agree and the total doesn't grow per tick.
                    final shown = worships.where((w) {
                      return WorshipGoal.isMet(w, recOf(w)) ||
                          WorshipSchedule.ruleApplies(
                            w,
                            selectedDate,
                            hijriOffset: hijriOffset,
                            isSpecialFastingDay: isSpecial,
                          );
                    }).toList();

                    if (records.isEmpty) {
                      return const _SectionMessage(
                        'لم يتم تسجيل أي عبادات في هذا اليوم',
                      );
                    }
                    final doneCount = shown
                        .where((w) => WorshipGoal.isMet(w, recOf(w)))
                        .length;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'أنجزت $doneCount من ${shown.length}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final w in shown)
                          _HistoryWorshipRow(worship: w, record: recOf(w)),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final FaIconData icon;
  final String title;
  final Widget child;

  const _Section({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FaIcon(icon, size: 16, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _SectionLoading extends StatelessWidget {
  const _SectionLoading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 8),
    child: LinearProgressIndicator(minHeight: 3),
  );
}

class _SectionMessage extends StatelessWidget {
  final String text;
  const _SectionMessage(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
  );
}

class _HistoryPrayer extends StatelessWidget {
  final PrayerStatus prayer;
  const _HistoryPrayer({required this.prayer});

  @override
  Widget build(BuildContext context) {
    final style = PrayerStatusStyle.of(prayer.state);
    return Semantics(
      label: 'صلاة ${prayer.prayerName}: ${style.label}',
      excludeSemantics: true,
      child: Column(
        children: [
          FaIcon(style.icon, color: style.color, size: 20),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              prayer.prayerName,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              style.label,
              style: TextStyle(fontSize: 11, color: style.color),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryWorshipRow extends StatelessWidget {
  final WorshipModel worship;
  final DailyRecord? record;

  const _HistoryWorshipRow({required this.worship, required this.record});

  @override
  Widget build(BuildContext context) {
    final w = worship;
    final rec = record;
    final isDone = WorshipGoal.isMet(w, rec);
    final showValue =
        rec != null &&
        w.type != WorshipType.boolean_ &&
        !WorshipGoal.isFastingDaysGoal(w);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: FaIcon(
              isDone ? FontAwesomeIcons.circleCheck : FontAwesomeIcons.circle,
              color: isDone ? AppColors.primary : AppColors.textLight,
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              w.name,
              style: TextStyle(
                fontSize: 14,
                color: isDone ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: isDone ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          if (showValue) ...[
            const SizedBox(width: 8),
            Text(
              '${rec.currentValue} / ${WorshipGoal.targetFor(w)}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.emerald,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
