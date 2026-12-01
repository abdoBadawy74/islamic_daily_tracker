import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

class PrayerTimesBannerWidget extends ConsumerWidget {
  const PrayerTimesBannerWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider).value ?? const AppSettings();
    final calculated = PrayerTimeService.getPrayerTimes(
      settings.latitude,
      settings.longitude,
    );

    final now = DateTime.now();
    String? nextPrayer;
    for (final name in AppConstants.prayerNames) {
      final dt = calculated[name]!;
      if (dt.isAfter(now)) {
        nextPrayer = name;
        break;
      }
    }
    nextPrayer ??= AppConstants.prayerNames.first;

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.mosque_outlined,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'مواقيت الصلاة',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 13,
                    color: AppColors.emerald,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    settings.locationName,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.emerald,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // All 5 prayers in a single horizontal row, read-only
          Row(
            children: [
              for (int i = 0; i < AppConstants.prayerNames.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _PrayerTimeChip(
                    name: AppConstants.prayerNames[i],
                    time: PrayerTimeService.formatArabic12h(
                      calculated[AppConstants.prayerNames[i]]!,
                    ),
                    isNext: AppConstants.prayerNames[i] == nextPrayer,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _PrayerTimeChip extends StatelessWidget {
  final String name;
  final String time;
  final bool isNext;

  const _PrayerTimeChip({
    required this.name,
    required this.time,
    required this.isNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: isNext
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.beigeLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isNext
              ? AppColors.primary
              : AppColors.beigeDark.withValues(alpha: 0.7),
          width: isNext ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isNext ? AppColors.primaryDark : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              time,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isNext ? AppColors.primaryDark : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
