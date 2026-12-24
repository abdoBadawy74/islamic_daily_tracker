import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/settings/providers/adhan_catalog_provider.dart';
import 'package:path_provider/path_provider.dart';

/// Human-readable name of the adhan voice currently selected in [settings].
String currentAdhanVoiceLabel(AppSettings settings) {
  if (settings.selectedAdhanKey == 'custom' &&
      settings.customAdhanName.isNotEmpty) {
    return settings.customAdhanName;
  }
  return NotificationService.builtInAdhans[settings.selectedAdhanKey] ??
      NotificationService.builtInAdhans['adhan_qatami']!;
}

/// Full-screen adhan voice picker: built-in voices, downloadable voices with
/// preview, and a voice from the phone. Selection applies immediately.
class AdhanVoicePickerScreen extends ConsumerStatefulWidget {
  const AdhanVoicePickerScreen({super.key});

  @override
  ConsumerState<AdhanVoicePickerScreen> createState() =>
      _AdhanVoicePickerScreenState();
}

class _AdhanVoicePickerScreenState
    extends ConsumerState<AdhanVoicePickerScreen> {
  String? _previewLoadingKey;

  @override
  void dispose() {
    NotificationService().stopAdhanPreview();
    super.dispose();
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

  Future<void> _select(String value, AdhanCatalogState catalog) async {
    final actions = ref.read(homeActionsProvider);
    if (value.startsWith('online:')) {
      final key = value.substring('online:'.length);
      final item = OnlineAdhanItem.catalog.firstWhere((e) => e.key == key);
      final localPath = catalog.downloadedPaths[key];
      if (localPath == null) return;
      await actions.updateAdhanSettings(
        adhanEnabled: true,
        selectedAdhanKey: 'custom',
        customAdhanPath: localPath,
        customAdhanName: item.name,
      );
      return;
    }
    await actions.updateAdhanSettings(selectedAdhanKey: value);
  }

  Future<void> _pickFromPhone() async {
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

    await ref
        .read(homeActionsProvider)
        .updateAdhanSettings(
          adhanEnabled: true,
          selectedAdhanKey: 'custom',
          customAdhanPath: targetPath,
          customAdhanName: fileName,
        );
    _snack('تم تعيين الأذان: $fileName');
  }

  Future<void> _deletePhoneAdhan(AppSettings settings) async {
    await NotificationService().stopAdhanPreview();
    if (settings.customAdhanPath.isNotEmpty) {
      final file = File(settings.customAdhanPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await ref
        .read(homeActionsProvider)
        .updateAdhanSettings(
          selectedAdhanKey: 'adhan_qatami',
          customAdhanPath: '',
          customAdhanName: '',
        );
    _snack('تم حذف الأذان المضاف من الجهاز');
  }

  Future<void> _download(OnlineAdhanItem item) async {
    final ok = await ref
        .read(adhanCatalogProvider.notifier)
        .downloadAndSelect(item);
    if (ok) {
      _snack('تم تحميل وتعيين: ${item.name}');
    } else {
      _snack('تعذر التحميل، تأكد من اتصال الإنترنت', error: true);
    }
  }

  Future<void> _previewUrl(OnlineAdhanItem item) async {
    setState(() => _previewLoadingKey = item.key);
    final ok = await NotificationService().playAdhanUrl(item.url);
    if (!mounted) return;
    setState(() => _previewLoadingKey = null);
    if (!ok) {
      _snack('تعذر تشغيل المعاينة، تأكد من اتصال الإنترنت', error: true);
    }
  }

  Widget _spinner([double size = 20]) => SizedBox(
    width: 48,
    height: 48,
    child: Center(
      child: SizedBox(
        width: size,
        height: size,
        child: const CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  );

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 4),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        color: AppColors.primaryDark,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(appSettingsProvider).value ?? const AppSettings();
    final catalog = ref.watch(adhanCatalogProvider);

    String? activeOnlineKey;
    if (settings.selectedAdhanKey == 'custom' &&
        settings.customAdhanPath.isNotEmpty) {
      for (final entry in catalog.downloadedPaths.entries) {
        if (entry.value == settings.customAdhanPath) {
          activeOnlineKey = entry.key;
          break;
        }
      }
    }
    final groupValue =
        (settings.selectedAdhanKey == 'custom' && activeOnlineKey != null)
        ? 'online:$activeOnlineKey'
        : settings.selectedAdhanKey;
    final isPhoneCustomAdhan =
        settings.selectedAdhanKey == 'custom' &&
        settings.customAdhanName.isNotEmpty &&
        activeOnlineKey == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('اختيار صوت الأذان'),
        actions: [
          IconButton(
            onPressed: () => NotificationService().stopAdhanPreview(),
            icon: const FaIcon(FontAwesomeIcons.stop, size: 18),
            tooltip: 'إيقاف الصوت',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          if (!settings.adhanEnabled)
            AppCard(
              backgroundColor: AppColors.gold.withValues(alpha: 0.1),
              child: const Text(
                'صوت الأذان متوقف حالياً من الإعدادات؛ سيُفعَّل تلقائياً عند اختيار صوت محمّل أو من الهاتف.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          AppCard(
            child: RadioGroup<String>(
              groupValue: groupValue,
              onChanged: (val) {
                if (val != null) _select(val, catalog);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('أصوات مدمجة (تعمل دون إنترنت)'),
                  for (final entry in NotificationService.builtInAdhans.entries)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: entry.key,
                      activeColor: AppColors.primary,
                      title: Text(
                        entry.value,
                        style: const TextStyle(fontSize: 14),
                      ),
                      secondary: IconButton(
                        icon: const FaIcon(
                          FontAwesomeIcons.solidCirclePlay,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        tooltip: 'استماع',
                        onPressed: () =>
                            NotificationService().playBuiltInAdhan(entry.key),
                      ),
                    ),
                  if (isPhoneCustomAdhan) ...[
                    const Divider(height: 20),
                    _sectionTitle('من الهاتف'),
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: 'custom',
                      activeColor: AppColors.emerald,
                      title: Text(
                        settings.customAdhanName,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.emerald,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      secondary: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const FaIcon(
                              FontAwesomeIcons.solidCirclePlay,
                              size: 20,
                              color: AppColors.emerald,
                            ),
                            tooltip: 'استماع',
                            onPressed: () => NotificationService()
                                .playCustomAdhanFile(settings.customAdhanPath),
                          ),
                          IconButton(
                            icon: const FaIcon(
                              FontAwesomeIcons.trashCan,
                              size: 16,
                              color: AppColors.error,
                            ),
                            tooltip: 'حذف الأذان المضاف',
                            onPressed: () => _deletePhoneAdhan(settings),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 20),
                  _sectionTitle('أصوات للتحميل'),
                  for (final item in OnlineAdhanItem.catalog)
                    if (catalog.downloadedPaths.containsKey(item.key))
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: 'online:${item.key}',
                        activeColor: AppColors.emerald,
                        title: Text(
                          item.name,
                          style: const TextStyle(fontSize: 14),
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
                              icon: const FaIcon(
                                FontAwesomeIcons.solidCirclePlay,
                                size: 20,
                                color: AppColors.emerald,
                              ),
                              tooltip: 'استماع',
                              onPressed: () =>
                                  NotificationService().playCustomAdhanFile(
                                    catalog.downloadedPaths[item.key]!,
                                  ),
                            ),
                            IconButton(
                              icon: const FaIcon(
                                FontAwesomeIcons.trashCan,
                                size: 16,
                                color: AppColors.error,
                              ),
                              tooltip: 'حذف الأذان المحمّل',
                              onPressed: () => ref
                                  .read(adhanCatalogProvider.notifier)
                                  .deleteDownloaded(item),
                            ),
                          ],
                        ),
                      )
                    else
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: catalog.downloadingKeys.contains(item.key)
                            ? _spinner()
                            : IconButton(
                                icon: const FaIcon(
                                  FontAwesomeIcons.cloudArrowDown,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                tooltip: 'تحميل وتعيين',
                                onPressed: () => _download(item),
                              ),
                        title: Text(
                          item.name,
                          style: const TextStyle(fontSize: 14),
                        ),
                        subtitle: Text(
                          catalog.downloadingKeys.contains(item.key)
                              ? 'جاري التحميل في الخلفية...'
                              : 'اضغط استماع للمعاينة أو تحميل للحفظ',
                          style: TextStyle(
                            fontSize: 11,
                            color: catalog.downloadingKeys.contains(item.key)
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                        trailing: _previewLoadingKey == item.key
                            ? _spinner(18)
                            : IconButton(
                                icon: const FaIcon(
                                  FontAwesomeIcons.solidCirclePlay,
                                  size: 20,
                                  color: AppColors.primary,
                                ),
                                tooltip: 'استماع قبل التحميل',
                                onPressed: () => _previewUrl(item),
                              ),
                      ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: OutlinedButton.icon(
              onPressed: _pickFromPhone,
              icon: const FaIcon(FontAwesomeIcons.fileArrowUp, size: 16),
              label: const Text('إضافة أذان من الهاتف'),
            ),
          ),
        ],
      ),
    );
  }
}
