import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

class PrayerTimesBannerWidget extends ConsumerWidget {
  const PrayerTimesBannerWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(appSettingsProvider);
    final settings = settingsAsync.value ?? const AppSettings();
    final homeActions = ref.read(homeActionsProvider);

    final items = <_PrayerTimeEntry>[
      _PrayerTimeEntry(
        name: 'الفجر',
        hhmm: settings.prayerNotifTimes['الفجر'] ??
            AppSettings.defaultPrayerNotifTimes['الفجر']!,
        icon: Icons.wb_twilight_rounded,
        isShuruq: false,
      ),
      _PrayerTimeEntry(
        name: 'الشروق',
        hhmm: settings.shuruqTime,
        icon: Icons.wb_sunny_outlined,
        isShuruq: true,
      ),
      _PrayerTimeEntry(
        name: 'الظهر',
        hhmm: settings.prayerNotifTimes['الظهر'] ??
            AppSettings.defaultPrayerNotifTimes['الظهر']!,
        icon: Icons.wb_sunny_rounded,
        isShuruq: false,
      ),
      _PrayerTimeEntry(
        name: 'العصر',
        hhmm: settings.prayerNotifTimes['العصر'] ??
            AppSettings.defaultPrayerNotifTimes['العصر']!,
        icon: Icons.light_mode_outlined,
        isShuruq: false,
      ),
      _PrayerTimeEntry(
        name: 'المغرب',
        hhmm: settings.prayerNotifTimes['المغرب'] ??
            AppSettings.defaultPrayerNotifTimes['المغرب']!,
        icon: Icons.nights_stay_outlined,
        isShuruq: false,
      ),
      _PrayerTimeEntry(
        name: 'العشاء',
        hhmm: settings.prayerNotifTimes['العشاء'] ??
            AppSettings.defaultPrayerNotifTimes['العشاء']!,
        icon: Icons.bedtime_outlined,
        isShuruq: false,
      ),
    ];

    final nextName = _findNextPrayerName(items);

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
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
                      Icons.schedule_rounded,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'مواقيت الصلاة والشروق',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const Text(
                'اضغط لتعديل الوقت',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.38,
            ),
            itemBuilder: (context, index) {
              final item = items[index];
              final isNext = item.name == nextName;
              final accent = item.isShuruq
                  ? AppColors.goldDark
                  : isNext
                      ? AppColors.primaryDark
                      : AppColors.primary;

              return InkWell(
                onTap: () => _pickTime(context, homeActions, item),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.icon, size: 14, color: accent),
                          const SizedBox(width: 4),
                          Text(
                            item.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isNext
                                  ? AppColors.primaryDark
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatArabic12h(item.hhmm),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _findNextPrayerName(List<_PrayerTimeEntry> items) {
    final now = DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;
    for (final item in items) {
      final mins = _toMinutes(item.hhmm);
      if (mins > nowMinutes) return item.name;
    }
    return items.first.name;
  }

  int _toMinutes(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    return h * 60 + m;
  }

  String _formatArabic12h(String hhmm) {
    final parts = hhmm.split(':');
    final h = (int.tryParse(parts[0]) ?? 0).clamp(0, 23);
    final m = (int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0).clamp(0, 59);
    final isPm = h >= 12;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final mm = m.toString().padLeft(2, '0');
    return '$h12:$mm ${isPm ? 'م' : 'ص'}';
  }

  Future<void> _pickTime(
    BuildContext context,
    HomeActions homeActions,
    _PrayerTimeEntry item,
  ) async {
    final parts = item.hhmm.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 6,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'تحديد وقت ${item.name}',
    );
    if (picked == null) return;

    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    if (item.isShuruq) {
      await homeActions.updateShuruqTime(formatted);
    } else {
      await homeActions.updatePrayerNotification(item.name, time: formatted);
    }
  }
}

class _PrayerTimeEntry {
  final String name;
  final String hhmm;
  final IconData icon;
  final bool isShuruq;

  const _PrayerTimeEntry({
    required this.name,
    required this.hhmm,
    required this.icon,
    required this.isShuruq,
  });
}
