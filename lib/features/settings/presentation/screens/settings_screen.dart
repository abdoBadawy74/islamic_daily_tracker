import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/constants/app_constants.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/services/permissions_service.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/settings/presentation/screens/adhan_voice_picker_screen.dart';
import 'package:islamic_daily_tracker/features/settings/presentation/screens/privacy_policy_screen.dart';
import 'package:islamic_daily_tracker/features/settings/providers/settings_controller.dart';
import 'package:path_provider/path_provider.dart';

/// Settings: every change applies immediately (no save button). The name
/// field is saved on submit, when it loses focus, and when leaving the page.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _nameController = TextEditingController();
  final _nameFocus = FocusNode();
  late final SettingsController _controller;
  bool _nameLoaded = false;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(settingsControllerProvider);
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus) _saveName();
    });
  }

  @override
  void dispose() {
    // Persist any name edit that wasn't submitted.
    if (_nameLoaded) _controller.setUserName(_nameController.text);
    _nameFocus.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    if (!_nameLoaded) return;
    await _controller.setUserName(_nameController.text);
  }

  void _snack(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.error : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(appSettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات والملف الشخصي')),
      body: settingsAsync.when(
        data: (settings) {
          if (!_nameLoaded) {
            _nameController.text = settings.userName;
            _nameLoaded = true;
          }
          return GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            behavior: HitTestBehavior.translucent,
            child: ListView(
              padding: const EdgeInsets.only(top: 8, bottom: 32),
              children: [
                const _GroupLabel('عام'),
                _buildProfileCard(),
                _buildRamadanCard(settings),
                const _GroupLabel('المواقيت'),
                _buildLocationCard(settings),
                const _GroupLabel('التنبيهات والأذان'),
                ..._buildNotificationsCards(settings),
                const _GroupLabel('النظام'),
                _buildPermissionsCard(),
                _buildAboutCard(),
                const _GroupLabel('منطقة الخطر'),
                _buildDangerZone(),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('خطأ: $err')),
      ),
    );
  }

  // ---------------------------------------------------------------- Profile

  Widget _buildProfileCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
            icon: FontAwesomeIcons.solidUser,
            title: 'الملف الشخصي',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameController,
            focusNode: _nameFocus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) async {
              await _saveName();
              _snack('تم حفظ الاسم');
            },
            decoration: const InputDecoration(
              labelText: 'الاسم الكريم',
              hintText: 'اكتب اسمك ليظهر في الترحيب اليومي',
              helperText: 'يُحفظ تلقائياً',
              prefixIcon: Padding(
                padding: EdgeInsets.all(14),
                child: FaIcon(FontAwesomeIcons.solidIdBadge, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Ramadan

  Widget _buildRamadanCard(AppSettings settings) {
    final on = settings.isRamadanMode;
    return AppCard(
      backgroundColor: on
          ? AppColors.gold.withValues(alpha: 0.1)
          : AppColors.cardBg,
      border: on ? Border.all(color: AppColors.gold, width: 1.5) : null,
      child: _SettingsSwitchTile(
        value: on,
        title: 'وضع شهر رمضان المبارك',
        titleIcon: FontAwesomeIcons.solidMoon,
        bold: true,
        subtitle: 'عند التفعيل، تُضاف عبادات رمضان الخاصة (الصيام، التراويح، القيام، ختمة القرآن، الصدقة اليومية، الاعتكاف) تلقائيًا إلى جدول المحاسبة اليومية.',
        onChanged: (val) => _controller.setRamadanMode(val),
      ),
    );
  }

  // ------------------------------------------------- Location & calculation

  Widget _buildLocationCard(AppSettings settings) {
    final methodKey =
        PrayerTimeService.calculationMethodLabels.containsKey(
          settings.calculationMethod,
        )
        ? settings.calculationMethod
        : 'egyptian';
    final madhabKey = settings.madhab == 'hanafi' ? 'hanafi' : 'shafi';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
            icon: FontAwesomeIcons.locationDot,
            title: 'الموقع ومواقيت الصلاة',
          ),
          const SizedBox(height: 10),
          Text(
            'الموقع الحالي: ${settings.locationName}'
            '${settings.autoLocationEnabled ? ' (تلقائي)' : ''}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.emerald,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () async {
                  final ok = await ref
                      .read(homeActionsProvider)
                      .refreshAutoLocation();
                  _snack(
                    ok
                        ? 'تم تحديث الموقع ومواقيت الصلاة تلقائياً'
                        : 'تعذر تحديد الموقع، تأكد من تفعيل GPS والأذونات',
                  );
                },
                key: const ValueKey('settings_gps'),
                icon: const FaIcon(
                  FontAwesomeIcons.locationCrosshairs,
                  size: 16,
                ),
                label: const Text('تحديد تلقائي (GPS)'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showCityPicker(context),
                key: const ValueKey('settings_pick_city'),
                icon: const FaIcon(FontAwesomeIcons.city, size: 16),
                label: const Text('اختر مدينة'),
              ),
            ],
          ),
          const Divider(height: 24),
          const Text(
            'طريقة حساب المواقيت',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: ValueKey('method_$methodKey'),
            initialValue: methodKey,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Padding(
                padding: EdgeInsets.all(14),
                child: FaIcon(FontAwesomeIcons.calculator, size: 16),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: [
              for (final e in PrayerTimeService.calculationMethodLabels.entries)
                DropdownMenuItem(
                  value: e.key,
                  child: Text(
                    e.value,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
            ],
            onChanged: (val) {
              if (val != null && val != settings.calculationMethod) {
                _controller.setCalculationMethod(val);
              }
            },
          ),
          const SizedBox(height: 14),
          const Text(
            'المذهب في حساب العصر',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'shafi', label: Text('الجمهور')),
                ButtonSegment(value: 'hanafi', label: Text('الحنفي')),
              ],
              selected: {madhabKey},
              showSelectedIcon: false,
              onSelectionChanged: (sel) {
                final v = sel.first;
                if (v != settings.madhab) _controller.setMadhab(v);
              },
            ),
          ),
          const SizedBox(height: 4),
          Text(
            PrayerTimeService.madhabLabels[madhabKey]!,
            style: const TextStyle(fontSize: 11, color: AppColors.textLight),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تعديل التاريخ الهجري',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'اضبطه حسب رؤية الهلال في بلدك',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textLight,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.outlined(
                tooltip: 'إنقاص يوم',
                onPressed: settings.hijriAdjustment > -2
                    ? () => _controller.setHijriAdjustment(
                        settings.hijriAdjustment - 1,
                      )
                    : null,
                icon: const FaIcon(FontAwesomeIcons.minus, size: 14),
              ),
              SizedBox(
                width: 56,
                child: Text(
                  _formatAdjustment(settings.hijriAdjustment),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton.outlined(
                tooltip: 'زيادة يوم',
                onPressed: settings.hijriAdjustment < 2
                    ? () => _controller.setHijriAdjustment(
                        settings.hijriAdjustment + 1,
                      )
                    : null,
                icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatAdjustment(int d) {
    if (d == 0) return '0';
    return '${d > 0 ? '+' : '-'}${d.abs()} يوم';
  }

  // ---------------------------------------------------------- Notifications

  List<Widget> _buildNotificationsCards(AppSettings settings) {
    final actions = ref.read(homeActionsProvider);
    return [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionHeader(
              icon: FontAwesomeIcons.solidBell,
              title: 'تنبيهات الصلوات الخمس',
            ),
            const SizedBox(height: 8),
            const Text(
              'تُضبط مواعيد التنبيه تلقائياً حسب موقعك وطريقة الحساب',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 4),
            for (final prayer in AppConstants.prayerNames)
              _SettingsSwitchTile(
                value: settings.prayerNotifEnabled[prayer] ?? true,
                title: 'صلاة $prayer',
                onChanged: (val) =>
                    actions.updatePrayerNotification(prayer, enabled: val),
              ),
          ],
        ),
      ),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionHeader(
              icon: FontAwesomeIcons.solidMoon,
              title: 'تنبيهات الصيام',
            ),
            const SizedBox(height: 4),
            _SettingsSwitchTile(
              value: settings.fastingMonThuNotifEnabled,
              title: 'صيام الاثنين والخميس',
              onChanged: (val) =>
                  actions.updateFastingNotifications(monThu: val),
            ),
            _SettingsSwitchTile(
              value: settings.fastingWhiteDaysNotifEnabled,
              title: 'الأيام القمرية (13، 14، 15 هـ)',
              onChanged: (val) =>
                  actions.updateFastingNotifications(whiteDays: val),
            ),
            _SettingsSwitchTile(
              value: settings.fastingSpecialDaysNotifEnabled,
              title: 'الأيام الخاصة (عاشوراء، عرفة...)',
              onChanged: (val) =>
                  actions.updateFastingNotifications(specialDays: val),
            ),
          ],
        ),
      ),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionHeader(
              icon: FontAwesomeIcons.volumeHigh,
              title: 'صوت الأذان والإقامة',
            ),
            const SizedBox(height: 4),
            _SettingsSwitchTile(
              value: settings.adhanEnabled,
              title: 'تشغيل صوت الأذان مع تنبيه الصلاة',
              onChanged: (val) =>
                  actions.updateAdhanSettings(adhanEnabled: val),
            ),
            const Divider(height: 16),
            ListTile(
              key: const ValueKey('settings_adhan_voice'),
              contentPadding: EdgeInsets.zero,
              enabled: settings.adhanEnabled,
              leading: const _TileIcon(FontAwesomeIcons.music),
              title: const Text('اختيار صوت الأذان'),
              subtitle: Text(
                currentAdhanVoiceLabel(settings),
                style: const TextStyle(fontSize: 12, color: AppColors.emerald),
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const FaIcon(
                FontAwesomeIcons.chevronLeft,
                size: 14,
                color: AppColors.textLight,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AdhanVoicePickerScreen(),
                ),
              ),
            ),
            const Divider(height: 16),
            _buildIqamaTile(settings),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const ValueKey('settings_test_notification'),
                onPressed: () async {
                  await NotificationService().sendTestNotification(settings);
                  _snack('تم إرسال إشعار الصلاة التجريبي');
                },
                icon: const FaIcon(FontAwesomeIcons.solidBell, size: 16),
                label: const Text('اختبار إشعار الأذان الآن'),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _buildIqamaTile(AppSettings settings) {
    final hasCustom = settings.customIqamaName.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const _TileIcon(FontAwesomeIcons.personPraying),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'صوت الإقامة (بعد الأذان بـ 15 دقيقة)',
                    style: TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasCustom
                        ? settings.customIqamaName
                        : 'الافتراضي: إقامة الشيخ الحصري',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.emerald,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              key: const ValueKey('settings_iqama_play'),
              icon: const FaIcon(FontAwesomeIcons.play, size: 14),
              label: const Text('استماع'),
              onPressed: () {
                if (settings.customIqamaPath.isNotEmpty) {
                  NotificationService().playCustomAdhanFile(
                    settings.customIqamaPath,
                  );
                } else {
                  NotificationService().playDefaultIqama();
                }
              },
            ),
            TextButton.icon(
              key: const ValueKey('settings_iqama_pick'),
              icon: const FaIcon(FontAwesomeIcons.fileArrowUp, size: 14),
              label: const Text('اختيار من الهاتف'),
              onPressed: _pickCustomIqama,
            ),
            if (hasCustom)
              TextButton.icon(
                key: const ValueKey('settings_iqama_delete'),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                icon: const FaIcon(FontAwesomeIcons.trashCan, size: 14),
                label: const Text('حذف'),
                onPressed: () => _deleteCustomIqama(settings),
              ),
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------------ Permissions

  Widget _buildPermissionsCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
            icon: FontAwesomeIcons.userShield,
            title: 'صلاحيات التطبيق والبطارية',
          ),
          const SizedBox(height: 6),
          Text(
            defaultTargetPlatform == TargetPlatform.android
                ? 'لضمان عمل تنبيهات الأذان ومواقيت الصلاة بدقة حتى في الخلفية ووضع الصامت، امنح التطبيق صلاحيات الموقع والإشعارات والمنبهات الدقيقة وإلغاء تقييد البطارية.'
                : 'لضمان عمل تنبيهات الأذان ومواقيت الصلاة بدقة، امنح التطبيق صلاحيات الموقع والإشعارات.',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                await PermissionsService.requestAllRequiredPermissions();
                final status = await PermissionsService.getStatus();
                // Exact-alarm permission may have changed the schedule mode.
                await ref
                    .read(homeActionsProvider)
                    .refreshAutoLocation(requestPermission: false);
                _snack(
                  status.allGranted
                      ? 'جميع الصلاحيات مفعلة بنجاح'
                      : 'يرجى تفعيل الصلاحيات المتبقية من إعدادات الهاتف',
                );
              },
              key: const ValueKey('settings_grant_permissions'),
              icon: const FaIcon(FontAwesomeIcons.shieldHalved, size: 16),
              label: const Text('منح جميع الصلاحيات المطلوبة'),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ About

  Widget _buildAboutCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
            icon: FontAwesomeIcons.circleInfo,
            title: 'عن التطبيق',
          ),
          const SizedBox(height: 10),
          const Text(
            'تطبيق المحاسبة والعبادات اليومية',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'تطبيق إسلامي شامل مصمم لمساعدتك على الالتزام بالصلوات الخمس في أوقاتها، ومتابعة الورد القرآني، والأذكار المأثورة، وبناء العادات الإيمانية والمحافظة عليها على مدار العام مع وضع خاص لشهر رمضان المبارك.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'الإصدار: 1.0.0 • لا تنسونا من صالح دعائكم بظهر الغيب',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.goldDark,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const ValueKey('settings_privacy_policy'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PrivacyPolicyScreen(),
              ),
            ),
            icon: const FaIcon(FontAwesomeIcons.shieldHalved, size: 14),
            label: const Text('سياسة الخصوصية'),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Danger zone

  Widget _buildDangerZone() {
    return AppCard(
      backgroundColor: AppColors.error.withValues(alpha: 0.05),
      border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              FaIcon(
                FontAwesomeIcons.trashCan,
                color: AppColors.error,
                size: 18,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'إعادة ضبط سجلات المحاسبة',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'حذف سجلات الصلوات والعبادات اليومية السابقة',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              key: const ValueKey('settings_reset_data'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
              onPressed: _confirmResetData,
              child: const Text('إعادة ضبط'),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Actions

  Future<void> _pickCustomIqama() async {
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

    await ref
        .read(homeActionsProvider)
        .updateAdhanSettings(
          customIqamaPath: targetPath,
          customIqamaName: fileName,
        );
    _snack('تم تعيين صوت الإقامة: $fileName');
  }

  Future<void> _deleteCustomIqama(AppSettings settings) async {
    if (settings.customIqamaPath.isNotEmpty) {
      final file = File(settings.customIqamaPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await ref
        .read(homeActionsProvider)
        .updateAdhanSettings(customIqamaPath: '', customIqamaName: '');
    _snack('تم حذف صوت الإقامة المضاف');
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
                leading: const FaIcon(
                  FontAwesomeIcons.city,
                  size: 16,
                  color: AppColors.primary,
                ),
                title: Text(city.name),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _controller.selectPresetCity(city);
                  final method =
                      PrayerTimeService
                          .calculationMethodLabels[PrayerTimeService.defaultMethodForCity(
                        city.name,
                      )];
                  _snack('تم اختيار ${city.name} • طريقة الحساب: $method');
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

  Future<void> _confirmResetData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => const _ResetConfirmDialog(),
    );
    if (confirmed != true || !mounted) return;
    final repo = ref.read(settingsRepositoryProvider);
    await repo.resetAllData();
    ref.invalidate(dailyPrayersProvider);
    ref.invalidate(dailyRecordsProvider);
    ref.invalidate(dailyProgressProvider);
    _snack('تم تصفير جميع البيانات السابقة');
  }
}

/// Destructive-action confirmation: explains what is deleted and requires an
/// explicit acknowledgement before the red button is enabled.
class _ResetConfirmDialog extends StatefulWidget {
  const _ResetConfirmDialog();

  @override
  State<_ResetConfirmDialog> createState() => _ResetConfirmDialogState();
}

class _ResetConfirmDialogState extends State<_ResetConfirmDialog> {
  bool _acknowledged = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const FaIcon(
        FontAwesomeIcons.triangleExclamation,
        color: AppColors.error,
        size: 32,
      ),
      title: const Text('حذف جميع السجلات؟'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'سيتم حذف سجلات الصلوات والعبادات اليومية وكل الإنجازات السابقة نهائياً. لا يمكن التراجع عن هذا الإجراء.',
            style: TextStyle(height: 1.5),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _acknowledged,
            onChanged: (v) => setState(() => _acknowledged = v ?? false),
            title: const Text(
              'أفهم أن البيانات ستُحذف نهائياً',
              style: TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(context, false),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
          ),
          onPressed: _acknowledged ? () => Navigator.pop(context, true) : null,
          child: const Text('حذف نهائياً'),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final FaIconData icon;
  final String title;
  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: FaIcon(icon, size: 16, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

/// The single switch style used across the settings page.
class _SettingsSwitchTile extends StatelessWidget {
  final bool value;
  final String title;
  final String? subtitle;
  final FaIconData? titleIcon;
  final bool bold;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchTile({
    required this.value,
    required this.title,
    required this.onChanged,
    this.subtitle,
    this.titleIcon,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final titleText = Text(
      title,
      style: TextStyle(
        fontSize: bold ? 16 : 14,
        fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      ),
    );
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
      activeThumbColor: Colors.white,
      activeTrackColor: AppColors.primary,
      title: titleIcon == null
          ? titleText
          : Row(
              children: [
                FaIcon(titleIcon, size: 18, color: AppColors.goldDark),
                const SizedBox(width: 12),
                Expanded(child: titleText),
              ],
            ),
      subtitle: subtitle == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                subtitle!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
    );
  }
}

/// Small label above a group of setting cards.
class _GroupLabel extends StatelessWidget {
  final String text;
  const _GroupLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _TileIcon extends StatelessWidget {
  final FaIconData icon;
  const _TileIcon(this.icon);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      child: Center(child: FaIcon(icon, size: 16, color: AppColors.primary)),
    );
  }
}
