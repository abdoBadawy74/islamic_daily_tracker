import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/category_worship_list.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

class FastingCategoryScreen extends ConsumerWidget {
  const FastingCategoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final settingsAsync = ref.watch(appSettingsProvider);
    final homeActions = ref.read(homeActionsProvider);

    final fastingBadges = _getFastingBadges(selectedDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الصيام'),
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

            // Fasting Notifications Section
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 6),
              child: Text(
                'تنبيهات الصيام',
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
                    // Reminder time picker row
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE65100).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.access_time_rounded,
                            color: Color(0xFFE65100)),
                      ),
                      title: const Text(
                        'وقت التذكير (مساء اليوم السابق)',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'لتبييت النية وتجهيز السحور',
                        style:
                            TextStyle(fontSize: 11, color: AppColors.textLight),
                      ),
                      trailing: InkWell(
                        onTap: () => _pickFastingTime(
                          context,
                          homeActions,
                          settings.fastingNotifTime,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.beigeLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.beigeDark),
                          ),
                          child: Text(
                            settings.fastingNotifTime,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Divider(),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.fastingMonThuNotifEnabled,
                      activeThumbColor: const Color(0xFFE65100),
                      title: const Text(
                        'تنبيه صيام الاثنين والخميس',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'يذكّرك مساء الأحد ومساء الأربعاء',
                        style:
                            TextStyle(fontSize: 11, color: AppColors.textLight),
                      ),
                      onChanged: (val) =>
                          homeActions.updateFastingNotifications(monThu: val),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.fastingWhiteDaysNotifEnabled,
                      activeThumbColor: const Color(0xFFE65100),
                      title: const Text(
                        'تنبيه الأيام القمرية (13، 14، 15 هـ)',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'يذكّرك قبل كل يوم من الأيام البيض',
                        style:
                            TextStyle(fontSize: 11, color: AppColors.textLight),
                      ),
                      onChanged: (val) => homeActions
                          .updateFastingNotifications(whiteDays: val),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: settings.fastingSpecialDaysNotifEnabled,
                      activeThumbColor: const Color(0xFFE65100),
                      title: const Text(
                        'تنبيه الأيام الخاصة',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'عاشوراء، تاسوعاء، عرفة، عشر ذي الحجة، الست من شوال',
                        style:
                            TextStyle(fontSize: 11, color: AppColors.textLight),
                      ),
                      onChanged: (val) => homeActions
                          .updateFastingNotifications(specialDays: val),
                    ),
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

  Future<void> _pickFastingTime(
    BuildContext context,
    HomeActions homeActions,
    String currentHhMm,
  ) async {
    final parts = currentHhMm.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 20,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'اختر وقت تذكير الصيام',
    );
    if (picked == null) return;

    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await homeActions.updateFastingNotifications(time: formatted);
  }
}
