import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/mushaf_sheets.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/quran_progress_card.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';

/// Opens the Mushaf at [pos]. A position that names a surah/ayah lands on
/// that ayah (page resolved by the Mushaf itself); a bare page number opens
/// that page.
void openMushafAt(
  BuildContext context,
  MushafPosition pos, {
  bool openGharib = false,
}) {
  final page = pos.page.clamp(1, 604);
  final surah = pos.surahNumber != null
      ? QuranData.surahs.firstWhere(
          (s) => s.number == pos.surahNumber,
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

class QuranScreen extends ConsumerWidget {
  const QuranScreen({super.key});

  static MushafPosition _posFromResult(QuranSearchResult r) => MushafPosition(
    r.page,
    surahNumber: r.surahNumber,
    ayahNumber: r.ayahNumber,
  );

  void _openSearch(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MushafSearchSheet(
        onSelectResult: (r) => openMushafAt(context, _posFromResult(r)),
      ),
    );
  }

  void _openBookmarks(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MushafBookmarksSheet(
        onSelectPosition: (pos) => openMushafAt(context, pos),
      ),
    );
  }

  void _openJuzIndex(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MushafIndexSheet(
        currentPage: 1,
        initialTab: 1,
        onSelectPosition: (pos) => openMushafAt(context, pos),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surahs = ref.watch(filteredSurahsProvider);
    final query = ref.watch(surahSearchQueryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('مصحف المدينة المنورة'),
        actions: [
          IconButton(
            key: const ValueKey('quran_ayah_search'),
            icon: const FaIcon(FontAwesomeIcons.magnifyingGlass, size: 18),
            tooltip: 'بحث في آيات القرآن',
            onPressed: () => _openSearch(context),
          ),
          IconButton(
            key: const ValueKey('quran_bookmarks'),
            icon: const FaIcon(FontAwesomeIcons.solidBookmark, size: 18),
            tooltip: 'العلامات المرجعية',
            onPressed: () => _openBookmarks(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          const SliverToBoxAdapter(child: QuranProgressCard()),

          // Quick Mushaf tools
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  _QuickToolChip(
                    key: const ValueKey('quran_tool_juz'),
                    icon: FontAwesomeIcons.layerGroup,
                    label: 'الأجزاء',
                    color: AppColors.primary,
                    onTap: () => _openJuzIndex(context),
                  ),
                  const SizedBox(width: 8),
                  _QuickToolChip(
                    key: const ValueKey('quran_tool_gharib'),
                    icon: FontAwesomeIcons.bookOpen,
                    label: 'مكتبة التفسير',
                    color: AppColors.goldDark,
                    onTap: () => openMushafAt(
                      context,
                      const MushafPosition(1, surahNumber: 1, ayahNumber: 1),
                      openGharib: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _QuickToolChip(
                    key: const ValueKey('quran_tool_search'),
                    icon: FontAwesomeIcons.magnifyingGlass,
                    label: 'بحث بالآية',
                    color: AppColors.emerald,
                    onTap: () => _openSearch(context),
                  ),
                  const SizedBox(width: 8),
                  _QuickToolChip(
                    key: const ValueKey('quran_tool_bookmarks'),
                    icon: FontAwesomeIcons.solidBookmark,
                    label: 'العلامات',
                    color: const Color(0xFF7B4A12),
                    onTap: () => _openBookmarks(context),
                  ),
                ],
              ),
            ),
          ),

          // Surah search field
          const SliverToBoxAdapter(child: _SurahSearchField()),

          // List header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'سور القرآن الكريم — برواية حفص عن عاصم',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${toArabicDigits(surahs.length)} سورة',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (surahs.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.bookQuran,
                      size: 28,
                      color: AppColors.textLight,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'لا توجد سورة تطابق «${query.trim()}»',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 24),
              sliver: SliverList.builder(
                itemCount: surahs.length,
                itemBuilder: (context, index) =>
                    _SurahTile(surah: surahs[index]),
              ),
            ),
        ],
      ),
    );
  }
}

class _SurahSearchField extends ConsumerStatefulWidget {
  const _SurahSearchField();

  @override
  ConsumerState<_SurahSearchField> createState() => _SurahSearchFieldState();
}

class _SurahSearchFieldState extends ConsumerState<_SurahSearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: ref.read(surahSearchQueryProvider),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(surahSearchQueryProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: TextField(
        key: const ValueKey('quran_surah_search'),
        controller: _controller,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'ابحث عن سورة بالاسم أو الرقم',
          prefixIcon: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: FaIcon(
              FontAwesomeIcons.magnifyingGlass,
              size: 16,
              color: AppColors.primary,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: 44,
          ),
          suffixIcon: query.isNotEmpty
              ? IconButton(
                  key: const ValueKey('quran_surah_search_clear'),
                  tooltip: 'مسح',
                  icon: const FaIcon(FontAwesomeIcons.xmark, size: 16),
                  onPressed: () {
                    _controller.clear();
                    ref.read(surahSearchQueryProvider.notifier).state = '';
                    FocusScope.of(context).unfocus();
                  },
                )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
        onChanged: (val) {
          ref.read(surahSearchQueryProvider.notifier).state = val;
        },
      ),
    );
  }
}

class _SurahTile extends StatelessWidget {
  final SurahInfo surah;

  const _SurahTile({required this.surah});

  @override
  Widget build(BuildContext context) {
    final s = surah;
    return AppCard(
      key: ValueKey('surah_tile_${s.number}'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SurahDetailScreen(surah: s)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.gold.withValues(alpha: 0.7),
                width: 1.2,
              ),
            ),
            child: Text(
              toArabicDigits(s.number),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: AppColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'سُورَةُ ${s.nameArabic}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'UthmanicHafs',
                    fontSize: 20,
                    height: 1.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${s.revelationTypeArabic} • ${toArabicDigits(s.ayahCount)} آية • صفحة ${toArabicDigits(s.startPage)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const FaIcon(
            FontAwesomeIcons.chevronLeft,
            color: AppColors.textLight,
            size: 14,
          ),
        ],
      ),
    );
  }
}

class _QuickToolChip extends StatelessWidget {
  final FaIconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickToolChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: color.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withValues(alpha: 0.25)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FaIcon(icon, color: color, size: 18),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
