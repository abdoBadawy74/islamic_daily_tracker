import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/services/notification_service.dart';
import 'package:islamic_daily_tracker/core/services/settings_update_queue.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:path_provider/path_provider.dart';

class OnlineAdhanItem {
  final String key;
  final String name;
  final String fileName;
  final String url;

  const OnlineAdhanItem({
    required this.key,
    required this.name,
    required this.fileName,
    required this.url,
  });

  static const List<OnlineAdhanItem> catalog = [
    OnlineAdhanItem(
      key: 'abdulbasit',
      name: 'أذان الشيخ عبد الباسط عبد الصمد (كامل)',
      fileName: 'abdulbasit_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/abdulbasit-abdusamad-3-egypt.mp3',
    ),
    OnlineAdhanItem(
      key: 'naqshbandi',
      name: 'أذان الشيخ سيد النقشبندي (كامل)',
      fileName: 'naqshbandi_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/sheikh-al-naqshbandi.mp3',
    ),
    OnlineAdhanItem(
      key: 'minshawi',
      name: 'أذان الشيخ محمد صديق المنشاوي (كامل)',
      fileName: 'minshawi_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/mohamed-siddiq-el-minshawi-egypt-2.mp3',
    ),
    OnlineAdhanItem(
      key: 'refaat',
      name: 'أذان الشيخ محمد رفعت (القاهرة)',
      fileName: 'refaat_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/muhammad-refaat-cairo.mp3',
    ),
    OnlineAdhanItem(
      key: 'hosary',
      name: 'أذان الشيخ الحصري (كامل)',
      fileName: 'hosary_adhan.mp3',
      url:
          'https://archive.org/download/20240913_20240913_1950/%D8%A7%D9%84%D8%AD%D8%B5%D8%B1%D9%8A%20%D8%A7%D9%84%D8%A3%D8%B0%D8%A7%D9%86.mp3',
    ),
    OnlineAdhanItem(
      key: 'ali_mulla',
      name: 'أذان الشيخ علي أحمد ملا (الحرم المكي)',
      fileName: 'ali_mulla_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/ali-ibn-ahmad-mala-hq.mp3',
    ),
    OnlineAdhanItem(
      key: 'mustafa_ismail',
      name: 'أذان الشيخ مصطفى إسماعيل (مصر)',
      fileName: 'mustafa_ismail_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/mustafa-ismail-egypt.mp3',
    ),
    OnlineAdhanItem(
      key: 'banna',
      name: 'أذان الشيخ محمود علي البنا (القاهرة)',
      fileName: 'banna_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/mahmoud-ali-al-banna-cairo.mp3',
    ),
    OnlineAdhanItem(
      key: 'madinah',
      name: 'أذان المسجد النبوي الشريف (المدينة)',
      fileName: 'madinah_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/adhan-al-haram-al-madani-al-madinah-2.mp3',
    ),
    OnlineAdhanItem(
      key: 'aqsa',
      name: 'أذان المسجد الأقصى المبارك (القدس)',
      fileName: 'aqsa_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/adhan-al-aqsa-jerusalem.mp3',
    ),
    OnlineAdhanItem(
      key: 'yasser_dosari',
      name: 'أذان الشيخ ياسر الدوسري (السعودية)',
      fileName: 'yasser_dosari_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/yasser-al-dosari-saudi-arabia.mp3',
    ),
    OnlineAdhanItem(
      key: 'arkani',
      name: 'أذان الشيخ عبد الولي الأركاني (كامل)',
      fileName: 'arkani_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/abdul-wali-al-arkani.mp3',
    ),
    OnlineAdhanItem(
      key: 'nafees',
      name: 'أذان الشيخ أحمد النفيس (كامل)',
      fileName: 'nafees_adhan.mp3',
      url:
          'https://archive.org/download/adhan-mp3-collection/ahmad-al-nafees.mp3',
    ),
    OnlineAdhanItem(
      key: 'ahmed_imadi',
      name: 'أذان الشيخ أحمد العمادي (كامل)',
      fileName: 'ahmed_imadi_adhan.mp3',
      url:
          'https://archive.org/download/adhan.notifications/Ahmed_al_Imadi_Adhan.mp3',
    ),
    OnlineAdhanItem(
      key: 'mokhtar',
      name: 'أذان الشيخ مختار الحاج سليمان (كامل)',
      fileName: 'mokhtar_adhan.mp3',
      url:
          'https://archive.org/download/adhan.notifications/Mokhtar_Hadj_Slimane_Adhan.mp3',
    ),
  ];

  static Future<String> localPathFor(String fileName) async {
    final docDir = await getApplicationDocumentsDirectory();
    final adhanDir = Directory('${docDir.path}/adhan');
    if (!await adhanDir.exists()) {
      await adhanDir.create(recursive: true);
    }
    return '${adhanDir.path}/$fileName';
  }
}

class AdhanCatalogState {
  final Set<String> downloadingKeys;
  final Map<String, String> downloadedPaths; // key -> local file path

  const AdhanCatalogState({
    this.downloadingKeys = const {},
    this.downloadedPaths = const {},
  });

  AdhanCatalogState copyWith({
    Set<String>? downloadingKeys,
    Map<String, String>? downloadedPaths,
  }) {
    return AdhanCatalogState(
      downloadingKeys: downloadingKeys ?? this.downloadingKeys,
      downloadedPaths: downloadedPaths ?? this.downloadedPaths,
    );
  }
}

class AdhanCatalogNotifier extends StateNotifier<AdhanCatalogState> {
  final Ref _ref;

  AdhanCatalogNotifier(this._ref) : super(const AdhanCatalogState()) {
    refreshDownloaded();
  }

  Future<void> refreshDownloaded() async {
    final map = <String, String>{};
    for (final item in OnlineAdhanItem.catalog) {
      final path = await OnlineAdhanItem.localPathFor(item.fileName);
      if (await File(path).exists()) {
        map[item.key] = path;
      }
    }
    state = state.copyWith(downloadedPaths: map);
  }

  /// Downloads in the background (persists even if SettingsScreen is closed).
  Future<bool> downloadAndSelect(OnlineAdhanItem item) async {
    if (state.downloadingKeys.contains(item.key)) return false;

    state = state.copyWith(
      downloadingKeys: {...state.downloadingKeys, item.key},
    );

    try {
      final resp = await http
          .get(Uri.parse(item.url))
          .timeout(const Duration(seconds: 60));
      if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
        throw Exception('HTTP ${resp.statusCode}');
      }

      final targetPath = await OnlineAdhanItem.localPathFor(item.fileName);
      await File(targetPath).writeAsBytes(resp.bodyBytes);

      final nextDownloaded = Map<String, String>.from(state.downloadedPaths);
      nextDownloaded[item.key] = targetPath;
      final nextDownloading = Set<String>.from(state.downloadingKeys)
        ..remove(item.key);

      state = state.copyWith(
        downloadingKeys: nextDownloading,
        downloadedPaths: nextDownloaded,
      );

      final updated = await SettingsUpdateQueue.update(
        _ref.read(settingsRepositoryProvider),
        (current) => current.copyWith(
          adhanEnabled: true,
          selectedAdhanKey: 'custom',
          customAdhanPath: targetPath,
          customAdhanName: item.name,
        ),
      );
      _ref.invalidate(appSettingsProvider);
      await NotificationService().syncAllNotifications(updated);
      return true;
    } catch (_) {
      final nextDownloading = Set<String>.from(state.downloadingKeys)
        ..remove(item.key);
      state = state.copyWith(downloadingKeys: nextDownloading);
      return false;
    }
  }

  Future<void> deleteDownloaded(OnlineAdhanItem item) async {
    await NotificationService().stopAdhanPreview();
    final path = state.downloadedPaths[item.key];
    if (path != null && await File(path).exists()) {
      await File(path).delete();
    }

    final nextDownloaded = Map<String, String>.from(state.downloadedPaths)
      ..remove(item.key);
    state = state.copyWith(downloadedPaths: nextDownloaded);

    var changed = false;
    final updated = await SettingsUpdateQueue.update(
      _ref.read(settingsRepositoryProvider),
      (current) {
        if (path == null || current.customAdhanPath != path) return current;
        changed = true;
        return current.copyWith(
          selectedAdhanKey: 'adhan_qatami',
          customAdhanPath: '',
          customAdhanName: '',
        );
      },
    );
    if (changed) {
      _ref.invalidate(appSettingsProvider);
      await NotificationService().syncAllNotifications(updated);
    }
  }
}

final adhanCatalogProvider =
    StateNotifierProvider<AdhanCatalogNotifier, AdhanCatalogState>((ref) {
  return AdhanCatalogNotifier(ref);
});
