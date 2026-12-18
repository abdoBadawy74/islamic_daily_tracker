import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/services/permissions_service.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/features/settings/providers/adhan_catalog_provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _nameController = TextEditingController();
  bool _isRamadanMode = false;
  bool _isLoaded = false;
  bool _hasUnsavedChanges = false;
  String _selectedAdhanKey = 'adhan_qatami';
  bool _adhanEnabled = true;
  String? _previewLoadingKey;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _initFields(AppSettings settings) {
    if (!_isLoaded) {
      _nameController.text = settings.userName;
      _isRamadanMode = settings.isRamadanMode;
      _selectedAdhanKey = settings.selectedAdhanKey;
      _adhanEnabled = settings.adhanEnabled;
      _isLoaded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(appSettingsProvider);

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_hasUnsavedChanges) return;
        final shouldSave = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('حفظ التغييرات'),
            content: const Text('هل تريد حفظ التغييرات قبل الخروج؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('لا'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('نعم'),
              ),
            ],
          ),
        );
        if (!context.mounted) return;
        if (shouldSave == true) {
          await _saveSettings(popAfter: true);
        } else if (shouldSave == false) {
          setState(() => _hasUnsavedChanges = false);
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الإعدادات والملف الشخصي'),
          actions: [
            TextButton(
              onPressed: () => _saveSettings(),
              child: const Text(
                'حفظ',
                style: TextStyle(
                  color: AppColors.textOnPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      body: settingsAsync.when(
        data: (settings) {
          _initFields(settings);

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Profile Section
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.person_outline, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text(
                            'الملف الشخصي',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _nameController,
                        onChanged: (_) =>
                            setState(() => _hasUnsavedChanges = true),
                        decoration: const InputDecoration(
                          labelText: 'الاسم الكريم',
                          hintText: 'اكتب اسمك ليظهر في الترحيب اليومي',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                      ),
                    ],
                  ),
                ),

                // Ramadan Mode Card
                AppCard(
                  backgroundColor: _isRamadanMode
                      ? AppColors.gold.withValues(alpha: 0.1)
                      : AppColors.cardBg,
                  border: _isRamadanMode
                      ? Border.all(color: AppColors.gold, width: 1.5)
                      : null,
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _isRamadanMode,
                        activeThumbColor: AppColors.gold,
                        contentPadding: EdgeInsets.zero,
                        title: const Row(
                          children: [
                            Icon(Icons.nightlight_round_outlined, color: AppColors.goldDark),
                            SizedBox(width: 8),
                            Text(
                              'وضع شهر رمضان المبارك',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        subtitle: const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'عند التفعيل، تُضاف عبادات رمضان الخاصة (الصيام، التراويح، القيام، ختمة القرآن، الصدقة اليومية، الاعتكاف) تلقائيًا إلى جدول المحاسبة اليومية.',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                        onChanged: (val) {
                          setState(() {
                            _isRamadanMode = val;
                            _hasUnsavedChanges = true;
                          });
                        },
                      ),
                    ],
                  ),
                ),

                // Location & Prayer Times Section
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.location_on_outlined, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text(
                            'الموقع ومواقيت الصلاة',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'الموقع الحالي: ${settings.locationName}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.emerald,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final ok = await ref
                                    .read(homeActionsProvider)
                                    .refreshAutoLocation();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      ok
                                          ? 'تم تحديث الموقع ومواقيت الصلاة تلقائياً'
                                          : 'تعذر تحديد الموقع، تأكد من تفعيل GPS والأذونات',
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.my_location_rounded, size: 18),
                              label: const Text('تحديد تلقائي (GPS)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _showCityPicker(context),
                            icon: const Icon(Icons.location_city_rounded, size: 18),
                            label: const Text('اختر مدينة'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Automatic Notifications Section
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.notifications_active_outlined,
                              color: AppColors.primary),
                          SizedBox(width: 8),
                          Text(
                            'التنبيهات التلقائية',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'تُضبط مواعيد التنبيه تلقائياً حسب موقعك الحالي',
                        style: TextStyle(fontSize: 11, color: AppColors.textLight),
                      ),
                      const Divider(height: 18),
                      const Text(
                        'تنبيهات الصلوات الخمس',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      for (final prayer in AppConstants.prayerNames)
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: settings.prayerNotifEnabled[prayer] ?? true,
                          activeThumbColor: AppColors.primary,
                          title: Text('صلاة $prayer'),
                          onChanged: (val) => ref
                              .read(homeActionsProvider)
                              .updatePrayerNotification(prayer, enabled: val),
                        ),
                      const Divider(height: 18),
                      const Text(
                        'تنبيهات الصيام',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFE65100),
                        ),
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: settings.fastingMonThuNotifEnabled,
                        activeThumbColor: const Color(0xFFE65100),
                        title: const Text('صيام الاثنين والخميس'),
                        onChanged: (val) => ref
                            .read(homeActionsProvider)
                            .updateFastingNotifications(monThu: val),
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: settings.fastingWhiteDaysNotifEnabled,
                        activeThumbColor: const Color(0xFFE65100),
                        title: const Text('الأيام القمرية (13، 14، 15 هـ)'),
                        onChanged: (val) => ref
                            .read(homeActionsProvider)
                            .updateFastingNotifications(whiteDays: val),
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: settings.fastingSpecialDaysNotifEnabled,
                        activeThumbColor: const Color(0xFFE65100),
                        title: const Text('الأيام الخاصة (عاشوراء، عرفة...)'),
                        onChanged: (val) => ref
                            .read(homeActionsProvider)
                            .updateFastingNotifications(specialDays: val),
                      ),
                      const Divider(height: 18),
                      const Text(
                        'صوت الأذان',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _adhanEnabled,
                        activeThumbColor: AppColors.primary,
                        title: const Text('تشغيل صوت الأذان مع تنبيه الصلاة'),
                        onChanged: (val) {
                          setState(() => _adhanEnabled = val);
                          ref
                              .read(homeActionsProvider)
                              .updateAdhanSettings(adhanEnabled: val);
                        },
                      ),
                      if (_adhanEnabled) ...[
                        const SizedBox(height: 4),
                        Builder(
                          builder: (context) {
                            final catalogState =
                                ref.watch(adhanCatalogProvider);
                            String? activeOnlineKey;
                            if (settings.selectedAdhanKey == 'custom' &&
                                settings.customAdhanPath.isNotEmpty) {
                              for (final entry
                                  in catalogState.downloadedPaths.entries) {
                                if (entry.value == settings.customAdhanPath) {
                                  activeOnlineKey = entry.key;
                                  break;
                                }
                              }
                            }
                            final effectiveGroupValue =
                                (_selectedAdhanKey == 'custom' &&
                                        activeOnlineKey != null)
                                    ? 'online:$activeOnlineKey'
                                    : _selectedAdhanKey;
                            final isPhoneCustomAdhan =
                                settings.customAdhanName.isNotEmpty &&
                                    !catalogState.downloadedPaths.values
                                        .contains(settings.customAdhanPath);

                            return RadioGroup<String>(
                              groupValue: effectiveGroupValue,
                              onChanged: (val) {
                                if (val == null) return;
                                if (val.startsWith('online:')) {
                                  final key = val.substring('online:'.length);
                                  final item = OnlineAdhanItem.catalog
                                      .firstWhere((e) => e.key == key);
                                  final localPath =
                                      catalogState.downloadedPaths[key];
                                  if (localPath == null) return;
                                  setState(() => _selectedAdhanKey = 'custom');
                                  ref
                                      .read(homeActionsProvider)
                                      .updateAdhanSettings(
                                        adhanEnabled: true,
                                        selectedAdhanKey: 'custom',
                                        customAdhanPath: localPath,
                                        customAdhanName: item.name,
                                      );
                                  return;
                                }
                                setState(() => _selectedAdhanKey = val);
                                ref
                                    .read(homeActionsProvider)
                                    .updateAdhanSettings(selectedAdhanKey: val);
                              },
                              child: Column(
                                children: [
                                  for (final entry in NotificationService
                                      .builtInAdhans.entries)
                                    RadioListTile<String>(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      value: entry.key,
                                      activeColor: AppColors.primary,
                                      title: Text(
                                        entry.value,
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                      secondary: IconButton(
                                        icon: const Icon(
                                            Icons.play_circle_outline,
                                            color: AppColors.primary),
                                        tooltip: 'استماع',
                                        onPressed: () => NotificationService()
                                            .playBuiltInAdhan(entry.key),
                                      ),
                                    ),
                                  for (final item in OnlineAdhanItem.catalog)
                                    if (catalogState.downloadedPaths
                                            .containsKey(item.key))
                                      RadioListTile<String>(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        value: 'online:${item.key}',
                                        activeColor: AppColors.emerald,
                                        title: Text(
                                          item.name,
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                        subtitle: const Text(
                                          'محمّل ويعمل بدون إنترنت',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.emerald,
                                          ),
                                        ),
                                        secondary: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                Icons.play_circle_outline,
                                                color: AppColors.emerald,
                                              ),
                                              tooltip: 'استماع',
                                              onPressed: () =>
                                                  NotificationService()
                                                      .playCustomAdhanFile(
                                                catalogState
                                                    .downloadedPaths[item.key]!,
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                color: AppColors.error,
                                              ),
                                              tooltip: 'حذف الأذان المحمّل',
                                              onPressed: () async {
                                                final wasActive =
                                                    settings.customAdhanPath ==
                                                        catalogState
                                                                .downloadedPaths[
                                                            item.key];
                                                await ref
                                                    .read(adhanCatalogProvider
                                                        .notifier)
                                                    .deleteDownloaded(item);
                                                if (wasActive && mounted) {
                                                  setState(() =>
                                                      _selectedAdhanKey =
                                                          'adhan_qatami');
                                                }
                                              },
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: catalogState.downloadingKeys
                                                .contains(item.key)
                                            ? const SizedBox(
                                                width: 40,
                                                height: 40,
                                                child: Center(
                                                  child: SizedBox(
                                                    width: 20,
                                                    height: 20,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : IconButton(
                                                icon: const Icon(
                                                  Icons.cloud_download_outlined,
                                                  color: AppColors.primary,
                                                ),
                                                tooltip: 'تحميل وتعيين',
                                                onPressed: () async {
                                                  final ok = await ref
                                                      .read(adhanCatalogProvider
                                                          .notifier)
                                                      .downloadAndSelect(item);
                                                  if (!mounted) return;
                                                  if (ok) {
                                                    setState(() {
                                                      _adhanEnabled = true;
                                                      _selectedAdhanKey =
                                                          'custom';
                                                    });
                                                    ScaffoldMessenger.of(
                                                            this.context)
                                                        .showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'تم تحميل وتعيين: ${item.name}',
                                                        ),
                                                      ),
                                                    );
                                                  } else {
                                                    ScaffoldMessenger.of(
                                                            this.context)
                                                        .showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'تعذر التحميل، تأكد من اتصال الإنترنت',
                                                        ),
                                                        backgroundColor:
                                                            AppColors.error,
                                                      ),
                                                    );
                                                  }
                                                },
                                              ),
                                        title: Text(
                                          item.name,
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                        subtitle: Text(
                                          catalogState.downloadingKeys
                                                  .contains(item.key)
                                              ? 'جاري التحميل في الخلفية...'
                                              : 'اضغط استماع للمعاينة أو تحميل للحفظ',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: catalogState.downloadingKeys
                                                    .contains(item.key)
                                                ? AppColors.primary
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                        trailing: _previewLoadingKey == item.key
                                            ? const SizedBox(
                                                width: 40,
                                                height: 40,
                                                child: Center(
                                                  child: SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : IconButton(
                                                icon: const Icon(
                                                  Icons.play_circle_outline,
                                                  color: AppColors.primary,
                                                ),
                                                tooltip: 'استماع قبل التحميل',
                                                onPressed: () async {
                                                  setState(() =>
                                                      _previewLoadingKey =
                                                          item.key);
                                                  final ok =
                                                      await NotificationService()
                                                          .playAdhanUrl(
                                                              item.url);
                                                  if (!mounted) return;
                                                  setState(() =>
                                                      _previewLoadingKey =
                                                          null);
                                                  if (!ok) {
                                                    ScaffoldMessenger.of(
                                                            this.context)
                                                        .showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'تعذر تشغيل المعاينة، تأكد من اتصال الإنترنت',
                                                        ),
                                                        backgroundColor:
                                                            AppColors.error,
                                                      ),
                                                    );
                                                  }
                                                },
                                              ),
                                      ),
                                  if (isPhoneCustomAdhan)
                                    RadioListTile<String>(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      value: 'custom',
                                      activeColor: AppColors.emerald,
                                      title: Text(
                                        'أذان خاص: ${settings.customAdhanName}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.emerald,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      secondary: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(
                                              Icons.play_circle_outline,
                                              color: AppColors.emerald,
                                            ),
                                            tooltip: 'استماع',
                                            onPressed: () =>
                                                NotificationService()
                                                    .playCustomAdhanFile(
                                              settings.customAdhanPath,
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              color: AppColors.error,
                                            ),
                                            tooltip: 'حذف الأذان المضاف',
                                            onPressed: () =>
                                                _deleteCustomAdhan(settings),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickCustomAdhan(context),
                              icon: const Icon(Icons.library_music_outlined,
                                  size: 18),
                              label: const Text('إضافة أذان من الهاتف'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            onPressed: () =>
                                NotificationService().stopAdhanPreview(),
                            icon: const Icon(Icons.stop_circle_outlined,
                                color: AppColors.error),
                            tooltip: 'إيقاف الصوت',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await NotificationService()
                                .sendTestNotification(settings);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('تم إرسال إشعار الصلاة التجريبي'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.notifications_active_rounded,
                              size: 18),
                          label: const Text('اختبار إشعار الأذان الآن'),
                        ),
                      ),
                      const Divider(height: 20),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.record_voice_over_outlined,
                            color: AppColors.primary),
                        title: const Text(
                          'صوت الإقامة (بعد الأذان بـ 15 دقيقة)',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          settings.customIqamaName.isNotEmpty
                              ? settings.customIqamaName
                              : 'الافتراضي: إقامة الشيخ الحصري (حيّ على الصلاة.. قد قامت الصلاة)',
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.emerald),
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.play_circle_outline,
                                  color: AppColors.emerald),
                              tooltip: 'استماع للإقامة',
                              onPressed: () {
                                if (settings.customIqamaPath.isNotEmpty) {
                                  NotificationService().playCustomAdhanFile(
                                      settings.customIqamaPath);
                                } else {
                                  NotificationService().playDefaultIqama();
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.upload_file_outlined,
                                  color: AppColors.primary),
                              tooltip: 'اختيار صوت إقامة من الهاتف',
                              onPressed: () => _pickCustomIqama(context),
                            ),
                            if (settings.customIqamaName.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: AppColors.error),
                                tooltip: 'حذف صوت الإقامة',
                                onPressed: () => _deleteCustomIqama(settings),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Permissions & Battery Optimization Card
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.verified_user_outlined,
                              color: AppColors.primary),
                          SizedBox(width: 8),
                          Text(
                            'صلاحيات التطبيق والبطارية',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'لضمان عمل تنبيهات الأذان ومواقيت الصلاة بدقة حتى في الخلفية ووضع الصامت، امنح التطبيق صلاحيات الموقع والإشعارات وإلغاء تقييد البطارية.',
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.5),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await PermissionsService
                                .requestAllRequiredPermissions();
                            if (!context.mounted) return;
                            final status =
                                await PermissionsService.getStatus();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  status.allGranted
                                      ? 'جميع الصلاحيات مفعلة بنجاح'
                                      : 'يرجى تفعيل الصلاحيات المتبقية من إعدادات الهاتف',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.security_rounded, size: 18),
                          label: const Text('منح جميع الصلاحيات المطلوبة'),
                        ),
                      ),
                    ],
                  ),
                ),

                // About App Card
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.info_outline, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text(
                            'عن التطبيق',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'تطبيق المحاسبة والعبادات اليومية',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'تطبيق إسلامي شامل مصمم لمساعدتك على الالتزام بالصلوات الخمس في أوقاتها، ومتابعة الورد القرآني، والأذكار المأثورة، وبناء العادات الإيمانية والمحافظة عليها على مدار العام مع وضع خاص لشهر رمضان المبارك.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.6),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'الإصدار: 1.0.0 • لا تنسونا من صالح دعائكم بظهر الغيب',
                        style: TextStyle(fontSize: 11, color: AppColors.goldDark, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

                // Reset Data Danger Zone
                AppCard(
                  backgroundColor: AppColors.error.withValues(alpha: 0.05),
                  border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.delete_forever, color: AppColors.error, size: 28),
                        title: const Text(
                          'إعادة ضبط سجلات المحاسبة',
                          style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
                        ),
                        subtitle: const Text(
                          'حذف سجلات الصلوات والعبادات اليومية السابقة',
                          style: TextStyle(fontSize: 11),
                        ),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.error,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          ),
                          onPressed: _confirmResetData,
                          child: const Text('إعادة ضبط', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    ),
    );
  }

  Future<void> _saveSettings({bool popAfter = false}) async {
    final repo = ref.read(settingsRepositoryProvider);
    final current = await repo.getSettings();

    final updated = current.copyWith(
      userName: _nameController.text.trim(),
      isRamadanMode: _isRamadanMode,
    );

    await repo.saveAllSettings(updated);
    ref.invalidate(appSettingsProvider);
    ref.invalidate(activeWorshipsProvider);

    if (mounted) {
      setState(() => _hasUnsavedChanges = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ الإعدادات بنجاح'),
          backgroundColor: AppColors.primary,
        ),
      );
      if (popAfter) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _pickCustomAdhan(BuildContext context) async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    if (files.isEmpty || files.first.path == null) return;

    final picked = File(files.first.path!);
    final fileName = files.first.name;
    final docDir = await getApplicationDocumentsDirectory();
    final adhanDir = Directory('${docDir.path}/adhan');
    if (!await adhanDir.exists()) {
      await adhanDir.create(recursive: true);
    }
    final targetPath = '${adhanDir.path}/$fileName';
    await picked.copy(targetPath);

    setState(() {
      _adhanEnabled = true;
      _selectedAdhanKey = 'custom';
    });
    await ref.read(homeActionsProvider).updateAdhanSettings(
          adhanEnabled: true,
          selectedAdhanKey: 'custom',
          customAdhanPath: targetPath,
          customAdhanName: fileName,
        );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم تعيين الأذان: $fileName')),
    );
  }

  Future<void> _deleteCustomAdhan(AppSettings settings) async {
    await NotificationService().stopAdhanPreview();
    if (settings.customAdhanPath.isNotEmpty) {
      final file = File(settings.customAdhanPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    if (mounted) {
      setState(() => _selectedAdhanKey = 'adhan_qatami');
    }
    await ref.read(homeActionsProvider).updateAdhanSettings(
          selectedAdhanKey: 'adhan_qatami',
          customAdhanPath: '',
          customAdhanName: '',
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حذف الأذان المضاف من الجهاز')),
    );
  }

  Future<void> _pickCustomIqama(BuildContext context) async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    if (files.isEmpty || files.first.path == null) return;

    final picked = File(files.first.path!);
    final fileName = files.first.name;
    final docDir = await getApplicationDocumentsDirectory();
    final adhanDir = Directory('${docDir.path}/adhan');
    if (!await adhanDir.exists()) {
      await adhanDir.create(recursive: true);
    }
    final targetPath = '${adhanDir.path}/iqama_$fileName';
    await picked.copy(targetPath);

    await ref.read(homeActionsProvider).updateAdhanSettings(
          customIqamaPath: targetPath,
          customIqamaName: fileName,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم تعيين صوت الإقامة: $fileName')),
    );
  }

  Future<void> _deleteCustomIqama(AppSettings settings) async {
    if (settings.customIqamaPath.isNotEmpty) {
      final file = File(settings.customIqamaPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await ref.read(homeActionsProvider).updateAdhanSettings(
          customIqamaPath: '',
          customIqamaName: '',
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حذف صوت الإقامة المضاف')),
    );
  }

  void _showCityPicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اختر المدينة'),
        content: SizedBox(
          width: double.maxFinite,
          height: 340,
          child: ListView.builder(
            itemCount: PrayerTimeService.presetCities.length,
            itemBuilder: (_, index) {
              final city = PrayerTimeService.presetCities[index];
              return ListTile(
                leading: const Icon(Icons.location_city, color: AppColors.primary),
                title: Text(city.name),
                onTap: () {
                  ref.read(homeActionsProvider).updateLocation(
                        latitude: city.latitude,
                        longitude: city.longitude,
                        locationName: city.name,
                        autoLocationEnabled: false,
                      );
                  Navigator.pop(ctx);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  void _confirmResetData() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد إعادة الضبط'),
        content: const Text(
          'هل أنت متأكد من رغبتك في حذف جميع السجلات والإنجازات السابقة؟ لا يمكن التراجع عن هذا الإجراء.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              final repo = ref.read(settingsRepositoryProvider);
              await repo.resetAllData();
              ref.invalidate(dailyPrayersProvider);
              ref.invalidate(dailyRecordsProvider);
              ref.invalidate(dailyProgressProvider);
              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم تصفير جميع البيانات السابقة')),
                );
              }
            },
            child: const Text('تأكيد الحذف'),
          ),
        ],
      ),
    );
  }
}
