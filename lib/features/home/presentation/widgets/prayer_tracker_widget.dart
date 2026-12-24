import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/prayer_status.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

/// Visual config of a prayer status: always icon + label + colour, so the
/// state never relies on colour alone.
class PrayerStatusStyle {
  final FaIconData icon;
  final Color color;
  final String label;

  const PrayerStatusStyle(this.icon, this.color, this.label);

  static PrayerStatusStyle of(PrayerState state) {
    switch (state) {
      case PrayerState.onTime:
        return const PrayerStatusStyle(
          FontAwesomeIcons.circleCheck,
          AppColors.primary,
          'في وقتها',
        );
      case PrayerState.late_:
        return const PrayerStatusStyle(
          FontAwesomeIcons.clock,
          Color(0xFFE08600),
          'متأخرة',
        );
      case PrayerState.missed:
        return const PrayerStatusStyle(
          FontAwesomeIcons.circleXmark,
          AppColors.error,
          'فائتة',
        );
      case PrayerState.notRecorded:
        return const PrayerStatusStyle(
          FontAwesomeIcons.circle,
          AppColors.textLight,
          'لم تُسجّل',
        );
    }
  }
}

/// Stable English slug of a prayer name for keys (e.g. 'fajr').
String prayerSlug(String arabicName) {
  final i = AppConstants.prayerNames.indexOf(arabicName);
  return i >= 0 ? AppConstants.prayerNamesEn[i] : arabicName;
}

class PrayerTrackerWidget extends ConsumerWidget {
  const PrayerTrackerWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prayersAsync = ref.watch(dailyPrayersProvider);
    final prayers = prayersAsync.value;
    final prayedCount = prayers == null
        ? 0
        : prayers
              .where(
                (p) =>
                    p.state == PrayerState.onTime ||
                    p.state == PrayerState.late_,
              )
              .length;

    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const FaIcon(
                  FontAwesomeIcons.personPraying,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الصلوات الخمس',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'اضغط على الصلاة لتسجيل حالتها',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$prayedCount / 5',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          prayersAsync.when(
            data: (prayers) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < prayers.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _PrayerChip(
                      key: ValueKey(
                        'prayer-chip-${prayerSlug(prayers[i].prayerName)}',
                      ),
                      prayer: prayers[i],
                      onTap: () =>
                          showPrayerStatusSheet(context, ref, prayers[i]),
                    ),
                  ),
                ],
              ],
            ),
            loading: () => const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'تعذر تحميل الصلوات، اسحب للأسفل لإعادة المحاولة',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.error, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the status picker for [prayer]; the chosen status is saved for the
/// selected date and the sheet closes.
Future<void> showPrayerStatusSheet(
  BuildContext context,
  WidgetRef ref,
  PrayerStatus prayer,
) async {
  final settings = ref.read(appSettingsProvider).value;
  String? timeLabel;
  if (settings != null) {
    final times = PrayerTimeService.getPrayerTimesForSettings(
      settings,
      date: ref.read(selectedDateProvider),
    );
    final t = times[prayer.prayerName];
    if (t != null) timeLabel = PrayerTimeService.formatArabic12h(t);
  }

  final chosen = await showModalBottomSheet<PrayerState>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => PrayerStatusSheet(prayer: prayer, timeLabel: timeLabel),
  );
  if (chosen == null) return;
  await ref.read(homeActionsProvider).setPrayerStatus(prayer, chosen);
}

class PrayerStatusSheet extends StatelessWidget {
  final PrayerStatus prayer;
  final String? timeLabel;

  const PrayerStatusSheet({super.key, required this.prayer, this.timeLabel});

  @override
  Widget build(BuildContext context) {
    final current = prayer.state;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'صلاة ${prayer.prayerName}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            if (timeLabel != null) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const FaIcon(
                    FontAwesomeIcons.clock,
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'الوقت: $timeLabel',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            _StatusOption(
              key: const ValueKey('prayer-status-onTime'),
              icon: FontAwesomeIcons.circleCheck,
              color: AppColors.primary,
              label: 'في وقتها',
              selected: current == PrayerState.onTime,
              onTap: () => Navigator.pop(context, PrayerState.onTime),
            ),
            const SizedBox(height: 8),
            _StatusOption(
              key: const ValueKey('prayer-status-late'),
              icon: FontAwesomeIcons.clock,
              color: PrayerStatusStyle.of(PrayerState.late_).color,
              label: 'قضاء / متأخرة',
              selected: current == PrayerState.late_,
              onTap: () => Navigator.pop(context, PrayerState.late_),
            ),
            const SizedBox(height: 8),
            _StatusOption(
              key: const ValueKey('prayer-status-missed'),
              icon: FontAwesomeIcons.circleXmark,
              color: AppColors.error,
              label: 'فاتتني',
              selected: current == PrayerState.missed,
              onTap: () => Navigator.pop(context, PrayerState.missed),
            ),
            if (current != PrayerState.notRecorded) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                key: const ValueKey('prayer-status-clear'),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: AppColors.textSecondary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () =>
                    Navigator.pop(context, PrayerState.notRecorded),
                icon: const FaIcon(FontAwesomeIcons.arrowRotateLeft, size: 16),
                label: const Text('إلغاء التسجيل'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusOption extends StatelessWidget {
  final FaIconData icon;
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StatusOption({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? color.withValues(alpha: 0.12) : AppColors.beigeLight,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? color : AppColors.beigeDark,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                FaIcon(icon, color: color, size: 20),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 8),
                  Text(
                    'الحالية',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrayerChip extends StatelessWidget {
  final PrayerStatus prayer;
  final VoidCallback onTap;

  const _PrayerChip({super.key, required this.prayer, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final style = PrayerStatusStyle.of(prayer.state);
    final recorded = prayer.state != PrayerState.notRecorded;

    return Semantics(
      button: true,
      label: 'صلاة ${prayer.prayerName}: ${style.label}',
      excludeSemantics: true,
      child: Material(
        color: recorded
            ? style.color.withValues(alpha: 0.1)
            : AppColors.beigeLight,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: recorded ? style.color : AppColors.beigeDark,
                width: recorded ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FaIcon(style.icon, color: style.color, size: 20),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    prayer.prayerName,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    style.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: recorded ? style.color : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
