import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                _buildProfileCard(),
                _buildRamadanCard(settings),
                _buildLocationCard(settings),
                _buildNotificationsCard(settings),
                _buildPermissionsCard(),
                _buildAboutCard(),
                _buildDangerZone(),
                const SizedBox(height: 24),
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
            icon: Icons.person_outline,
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
              prefixIcon: Icon(Icons.badge_outlined),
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
      backgroundColor:
          on ? AppColors.gold.withValues(alpha: 0.1) : AppColors.cardBg,
      border: on ? Border.all(color: AppColors.gold, width: 1.5) : null,
      child: _SettingsSwitchTile(
        value: on,
        title: 'وضع شهر رمضان المبارك',
        titleIcon: Icons.nightlight_round_outlined,
        bold: true,
        subtitle:
            'عند التفعيل، تُضاف عبادات رمضان الخاصة (الصيام، التراويح، القيام، ختمة القرآن، الصدقة اليومية، الاعتكاف) تلقائيًا إلى جدول المحاسبة اليومية.',
        onChanged: (val) => _controller.setRamadanMode(val),
      ),
    );
  }

  // ------------------------------------------------- Location & calculation

  Widget _buildLocationCard(AppSettings settings) {
    final methodKey = PrayerTimeService.calculationMethodLabels
            .containsKey(settings.calculationMethod)
        ? settings.calculationMethod
        : 'egyptian';
    final madhabKey = settings.madhab == 'hanafi' ? 'hanafi' : 'shafi';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
            icon: Icons.location_on_outlined,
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
                  final ok =
                      await ref.read(homeActionsProvider).refreshAutoLocation();
                  _snack(ok
                      ? 'تم تحديث الموقع ومواقيت الصلاة تلقائياً'
                      : 'تعذر تحديد الموقع، تأكد من تفعيل GPS والأذونات');
                },
                icon: const Icon(Icons.my_location_rounded, size: 18),
                label: const Text('تحديد تلقائي (GPS)'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showCityPicker(context),
                icon: const Icon(Icons.location_city_rounded, size: 18),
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
              prefixIcon: Icon(Icons.calculate_outlined),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                      style:
                          TextStyle(fontSize: 11, color: AppColors.textLight),
                    ),
                  ],
                ),
              ),
              IconButton.outlined(
                tooltip: 'إنقاص يوم',
                onPressed: settings.hijriAdjustment > -2
                    ? () => _controller
                        .setHijriAdjustment(settings.hijriAdjustment - 1)
                    : null,
                icon: const Icon(Icons.remove),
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
                    ? () => _controller
                        .setHijriAdjustment(settings.hijriAdjustment + 1)
                    : null,
                icon: const Icon(Icons.add),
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

  Widget _buildNotificationsCard(AppSettings settings) {
    final actions = ref.read(homeActionsProvider);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
            icon: Icons.notifications_active_outlined,
            title: 'التنبيهات التلقائية',
          ),
          const SizedBox(height: 4),
          const Text(
            'تُضبط مواعيد التنبيه تلقائياً حسب موقعك وطريقة الحساب',
            style: TextStyle(fontSize: 11, color: AppColors.textLight),
          ),
          const Divider(height: 18),
          const _SubHeader('تنبيهات الصلوات الخمس'),
          for (final prayer in AppConstants.prayerNames)
            _SettingsSwitchTile(
              value: settings.prayerNotifEnabled[prayer] ?? true,
              title: 'صلاة $prayer',
              onChanged: (val) =>
                  actions.updatePrayerNotification(prayer, enabled: val),
            ),
          const Divider(height: 18),
          const _SubHeader('تنبيهات الصيام'),
          _SettingsSwitchTile(
            value: settings.fastingMonThuNotifEnabled,
            title: 'صيام الاثنين والخميس',
            onChanged: (val) => actions.updateFastingNotifications(monThu: val),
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
          const Divider(height: 18),
          const _SubHeader('صوت الأذان والإقامة'),
          _SettingsSwitchTile(
            value: settings.adhanEnabled,
            title: 'تشغيل صوت الأذان مع تنبيه الصلاة',
            onChanged: (val) => actions.updateAdhanSettings(adhanEnabled: val),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            enabled: settings.adhanEnabled,
            leading:
                const Icon(Icons.queue_music_rounded, color: AppColors.primary),
            title: const Text('اختيار صوت الأذان'),
            subtitle: Text(
              currentAdhanVoiceLabel(settings),
              style: const TextStyle(fontSize: 12, color: AppColors.emerald),
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_left_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AdhanVoicePickerScreen(),
              ),
            ),
          ),
          _buildIqamaTile(settings),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                await NotificationService().sendTestNotification(settings);
                _snack('تم إرسال إشعار الصلاة التجريبي');
              },
              icon: const Icon(Icons.notifications_active_rounded, size: 18),
              label: const Text('اختبار إشعار الأذان الآن'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIqamaTile(AppSettings settings) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.record_voice_over_outlined,
          color: AppColors.primary),
      title: const Text('صوت الإقامة (بعد الأذان بـ 15 دقيقة)'),
      subtitle: Text(
        settings.customIqamaName.isNotEmpty
            ? settings.customIqamaName
            : 'الافتراضي: إقامة الشيخ الحصري',
        style: const TextStyle(fontSize: 12, color: AppColors.emerald),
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
                NotificationService()
                    .playCustomAdhanFile(settings.customIqamaPath);
              } else {
                NotificationService().playDefaultIqama();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.upload_file_outlined,
                color: AppColors.primary),
            tooltip: 'اختيار صوت إقامة من الهاتف',
            onPressed: _pickCustomIqama,
          ),
          if (settings.customIqamaName.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              tooltip: 'حذف صوت الإقامة',
              onPressed: () => _deleteCustomIqama(settings),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Permissions

  Widget _buildPermissionsCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
            icon: Icons.verified_user_outlined,
            title: 'صلاحيات التطبيق والبطارية',
          ),
          const SizedBox(height: 6),
          Text(
            defaultTargetPlatform == TargetPlatform.android
                ? 'لضمان عمل تنبيهات الأذان ومواقيت الصلاة بدقة حتى في الخلفية ووضع الصامت، امنح التطبيق صلاحيات الموقع والإشعارات والمنبهات الدقيقة وإلغاء تقييد البطارية.'
                : 'لضمان عمل تنبيهات الأذان ومواقيت الصلاة بدقة، امنح التطبيق صلاحيات الموقع والإشعارات.',
            style: const TextStyle(
                fontSize: 12, color: AppColors.textSecondary, height: 1.5),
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
                _snack(status.allGranted
                    ? 'جميع الصلاحيات مفعلة بنجاح'
                    : 'يرجى تفعيل الصلاحيات المتبقية من إعدادات الهاتف');
              },
              icon: const Icon(Icons.security_rounded, size: 18),
              label: const Text('منح جميع الصلاحيات المطلوبة'),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ About

  Widget _buildAboutCard() {
    return const AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(icon: Icons.info_outline, title: 'عن التطبيق'),
          SizedBox(height: 10),
          Text(
            'تطبيق المحاسبة والعبادات اليومية',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 4),
          Text(
            'تطبيق إسلامي شامل مصمم لمساعدتك على الالتزام بالصلوات الخمس في أوقاتها، ومتابعة الورد القرآني، والأذكار المأثورة، وبناء العادات الإيمانية والمحافظة عليها على مدار العام مع وضع خاص لشهر رمضان المبارك.',
            style: TextStyle(
                fontSize: 12, color: AppColors.textSecondary, height: 1.6),
          ),
          SizedBox(height: 8),
          Text(
            'الإصدار: 1.0.0 • لا تنسونا من صالح دعائكم بظهر الغيب',
            style: TextStyle(
                fontSize: 11,
                color: AppColors.goldDark,
                fontWeight: FontWeight.bold),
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
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading:
            const Icon(Icons.delete_forever, color: AppColors.error, size: 28),
        title: const Text(
          'إعادة ضبط سجلات المحاسبة',
          style:
              TextStyle(color: AppColors.error, fontWeight: FontWeight.bold),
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

    await ref.read(homeActionsProvider).updateAdhanSettings(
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
    await ref.read(homeActionsProvider).updateAdhanSettings(
          customIqamaPath: '',
          customIqamaName: '',
        );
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
                leading:
                    const Icon(Icons.location_city, color: AppColors.primary),
                title: Text(city.name),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _controller.selectPresetCity(city);
                  final method = PrayerTimeService.calculationMethodLabels[
                      PrayerTimeService.defaultMethodForCity(city.name)];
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
      icon: const Icon(Icons.warning_amber_rounded,
          color: AppColors.error, size: 36),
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
  final IconData icon;
  final String title;
  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary),
        const SizedBox(width: 8),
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

class _SubHeader extends StatelessWidget {
  final String text;
  const _SubHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        color: AppColors.primaryDark,
      ),
    );
  }
}

/// The single switch style used across the settings page.
class _SettingsSwitchTile extends StatelessWidget {
  final bool value;
  final String title;
  final String? subtitle;
  final IconData? titleIcon;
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
                Icon(titleIcon, color: AppColors.primary),
                const SizedBox(width: 8),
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
                    fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
    );
  }
}
