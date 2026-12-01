import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/prayer_tracker_widget.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

class PrayerCategoryScreen extends ConsumerWidget {
  const PrayerCategoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(appSettingsProvider);
    final homeActions = ref.read(homeActionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الصلاة'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. الفرائض الخمس
            const PrayerTrackerWidget(),

            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: Text(
                'السنن والنوافل والقيام',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),

            // 2. تكبيرة الإحرام - النوافل - صلاة الضحى - القيام - الوتر
            CategoryWorshipList(
              filter: (w) => w.category == 'prayer',
            ),

            // 3. تنبيهات الصلوات الخمس
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Text(
                'تنبيهات الصلوات الخمس',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),

            settingsAsync.when(
              data: (settings) => AppCard(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (int i = 0; i < AppConstants.prayerNames.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _PrayerNotificationTile(
                        prayerName: AppConstants.prayerNames[i],
                        enabled:
                            settings.prayerNotifEnabled[AppConstants.prayerNames[i]] ??
                                false,
                        timeString:
                            settings.prayerNotifTimes[AppConstants.prayerNames[i]] ??
                                AppSettings.defaultPrayerNotifTimes[
                                    AppConstants.prayerNames[i]]!,
                        onToggle: (val) => homeActions.updatePrayerNotification(
                          AppConstants.prayerNames[i],
                          enabled: val,
                        ),
                        onPickTime: () => _pickPrayerTime(
                          context,
                          homeActions,
                          AppConstants.prayerNames[i],
                          settings.prayerNotifTimes[AppConstants.prayerNames[i]] ??
                              AppSettings.defaultPrayerNotifTimes[
                                  AppConstants.prayerNames[i]]!,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              error: (err, _) => Center(child: Text('خطأ: $err')),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPrayerTime(
    BuildContext context,
    HomeActions homeActions,
    String prayerName,
    String currentHhMm,
  ) async {
    final parts = currentHhMm.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 12,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'اختر وقت تنبيه صلاة $prayerName',
    );
    if (picked == null) return;

    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await homeActions.updatePrayerNotification(prayerName, time: formatted);
  }
}

class _PrayerNotificationTile extends StatelessWidget {
  final String prayerName;
  final bool enabled;
  final String timeString;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  const _PrayerNotificationTile({
    required this.prayerName,
    required this.enabled,
    required this.timeString,
    required this.onToggle,
    required this.onPickTime,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (enabled ? AppColors.primary : AppColors.textLight)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              enabled
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_off_outlined,
              color: enabled ? AppColors.primary : AppColors.textLight,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'صلاة $prayerName',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  enabled ? 'التنبيه يومياً الساعة $timeString' : 'التنبيه متوقف',
                  style: TextStyle(
                    fontSize: 11,
                    color: enabled ? AppColors.emerald : AppColors.textLight,
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: onPickTime,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.beigeLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.beigeDark),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.access_time_rounded,
                      size: 14, color: AppColors.primaryDark),
                  const SizedBox(width: 4),
                  Text(
                    timeString,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Switch(
            value: enabled,
            activeThumbColor: AppColors.primary,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}
