import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/mushaf_sheets.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/quran_progress_card.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';

class QuranScreen extends ConsumerWidget {
  const QuranScreen({super.key});

  /// Opens the Mushaf at [pos]. When the position names a surah it is
  /// selected explicitly; otherwise the surah of the first ayah on the page.
  void _openPage(
    BuildContext context,
    WidgetRef ref,
    MushafPosition pos, {
    bool openGharib = false,
  }) {
    final page = pos.page.clamp(1, 604);
    int? surahNumber = pos.surahNumber;
    if (surahNumber == null) {
      final items = ref.read(allQuranPagesProvider).valueOrNull?[page];
      if (items != null && items.isNotEmpty) {
        surahNumber = items.first.surahNumber;
      }
    }
    final surah = surahNumber != null
        ? QuranData.surahs.firstWhere(
            (s) => s.number == surahNumber,
            orElse: () => QuranData.surahs.first,
          )
        : QuranData.surahs.lastWhere(
            (s) => s.startPage <= page,
            orElse: () => QuranData.surahs.first,
          );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SurahDetailScreen(
          surah: surah,
          initialPage: page,
          initialAyah: pos.surahNumber != null ? pos.ayahNumber : null,
          openGharibOnLoad: openGharib,
        ),
      ),
    );
  }

  static MushafPosition _posFromResult(QuranSearchResult r) => MushafPosition(
        r.page,
        surahNumber: r.surahNumber,
        ayahNumber: r.ayahNumber,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surahs = ref.watch(filteredSurahsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مصحف المدينة المنورة'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            tooltip: 'بحث في آيات القرآن',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => MushafSearchSheet(
                  onSelectResult: (r) => _openPage(context, ref, _posFromResult(r)),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.bookmarks_outlined),
            tooltip: 'العلامات المرجعية',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                builder: (_) => MushafBookmarksSheet(
                  onSelectPosition: (pos) => _openPage(context, ref, pos),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Quran Daily Progress Card
          const QuranProgressCard(),

          // Quick Mushaf Tools Strip
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                _QuickToolChip(
                  icon: Icons.layers_outlined,
                  label: 'الأجزاء',
                  color: AppColors.primary,
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => MushafIndexSheet(
                        currentPage: 1,
                        initialTab: 1,
                        onSelectPosition: (pos) => _openPage(context, ref, pos),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
                _QuickToolChip(
                  icon: Icons.auto_stories_outlined,
                  label: 'غريب القرآن',
                  color: AppColors.goldDark,
                  onTap: () => _openPage(
                    context,
                    ref,
                    const MushafPosition(1, surahNumber: 1, ayahNumber: 1),
                    openGharib: true,
                  ),
                ),
                const SizedBox(width: 8),
                _QuickToolChip(
                  icon: Icons.search_rounded,
                  label: 'بحث بالآية',
                  color: AppColors.emerald,
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => MushafSearchSheet(
                        onSelectResult: (r) => _openPage(context, ref, _posFromResult(r)),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
                _QuickToolChip(
                  icon: Icons.bookmarks_outlined,
                  label: 'العلامات',
                  color: const Color(0xFF7B4A12),
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      shape: const RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      builder: (_) => MushafBookmarksSheet(
                        onSelectPosition: (pos) => _openPage(context, ref, pos),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // Search Field for Surah
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ابحث عن سورة بالاسم أو الرقم...',
                prefixIcon: const Icon(Icons.search, color: AppColors.primary),
                suffixIcon: ref.watch(surahSearchQueryProvider).isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          ref.read(surahSearchQueryProvider.notifier).state = '';
                        },
                      )
                    : null,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onChanged: (val) {
                ref.read(surahSearchQueryProvider.notifier).state = val;
              },
            ),
          ),

          // Surahs List Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'سور القرآن الكريم — برواية حفص عن عاصم',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${toArabicDigits(surahs.length)} سورة',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textLight,
                  ),
                ),
              ],
            ),
          ),

          // Surahs ListView
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 20),
              itemCount: surahs.length,
              itemBuilder: (context, index) {
                final s = surahs[index];
                return AppCard(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SurahDetailScreen(surah: s),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary.withValues(alpha: 0.08),
                          border: Border.all(color: AppColors.gold, width: 1.2),
                        ),
                        child: Text(
                          toArabicDigits(s.number),
                          style: const TextStyle(
                            fontFamily: 'UthmanicHafs',
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'سُورَةُ ${s.nameArabic}',
                              style: const TextStyle(
                                fontFamily: 'UthmanicHafs',
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${s.revelationTypeArabic} • ${toArabicDigits(s.ayahCount)} آية',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'صفحة ${toArabicDigits(s.startPage)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.goldDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Icon(
                            Icons.chevron_left,
                            color: AppColors.textLight,
                            size: 20,
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickToolChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickToolChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 19),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
