import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/utils/quran_number_input.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_tafsir_repository.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';

class MushafThemePalette {
  final String key;
  final String label;
  final Color outerBg;
  final Color pageBg;
  final Color textColor;
  final Color borderOuter;
  final Color borderInner;
  final Color bannerBg;
  final Color bannerText;
  final Color badgeBg;
  final Color badgeText;
  final Color accent;
  final Color divider;
  final bool isDark;

  const MushafThemePalette({
    required this.key,
    required this.label,
    required this.outerBg,
    required this.pageBg,
    required this.textColor,
    required this.borderOuter,
    required this.borderInner,
    required this.bannerBg,
    required this.bannerText,
    required this.badgeBg,
    required this.badgeText,
    required this.accent,
    required this.divider,
    this.isDark = false,
  });

  static const MushafThemePalette madinah = MushafThemePalette(
    key: 'madinah',
    label: 'كريمي المدينة',
    outerBg: Color(0xFFF3ECDC),
    pageBg: Color(0xFFFFFCF3),
    textColor: Color(0xFF171410),
    borderOuter: Color(0xFFB89246),
    borderInner: Color(0xFFDEC58E),
    bannerBg: Color(0xFF123C29),
    bannerText: Color(0xFFFFF8E8),
    badgeBg: Color(0xFFF3E8D0),
    badgeText: Color(0xFF6B4C12),
    accent: Color(0xFF9C7628),
    divider: Color(0xFFE3D3B4),
  );

  static const MushafThemePalette sepia = MushafThemePalette(
    key: 'sepia',
    label: 'ورق عتيق',
    outerBg: Color(0xFFE8DAC0),
    pageBg: Color(0xFFF4E9D3),
    textColor: Color(0xFF2B1F11),
    borderOuter: Color(0xFF8C6935),
    borderInner: Color(0xFFC5A875),
    bannerBg: Color(0xFF4A3519),
    bannerText: Color(0xFFFDF3E1),
    badgeBg: Color(0xFFE6D5B6),
    badgeText: Color(0xFF4A3519),
    accent: Color(0xFF7D5A22),
    divider: Color(0xFFD0BA92),
  );

  static const MushafThemePalette pureWhite = MushafThemePalette(
    key: 'white',
    label: 'أبيض نقي',
    outerBg: Color(0xFFF1F4F2),
    pageBg: Color(0xFFFFFFFF),
    textColor: Color(0xFF111513),
    borderOuter: Color(0xFF1F6A4A),
    borderInner: Color(0xFFBBD3C7),
    bannerBg: Color(0xFF165B3F),
    bannerText: Color(0xFFFFFFFF),
    badgeBg: Color(0xFFEDF5F1),
    badgeText: Color(0xFF165B3F),
    accent: Color(0xFF165B3F),
    divider: Color(0xFFD6E3DC),
  );

  static const MushafThemePalette night = MushafThemePalette(
    key: 'night',
    label: 'وضع ليلي',
    outerBg: Color(0xFF0A110E),
    pageBg: Color(0xFF121C18),
    textColor: Color(0xFFEAE4D6),
    borderOuter: Color(0xFF8A6E36),
    borderInner: Color(0xFF394A42),
    bannerBg: Color(0xFF1B3529),
    bannerText: Color(0xFFF2E2BC),
    badgeBg: Color(0xFF1D2C26),
    badgeText: Color(0xFFD9BE7F),
    accent: Color(0xFFC8A964),
    divider: Color(0xFF283A32),
    isDark: true,
  );

  static const List<MushafThemePalette> all = [madinah, sepia, pureWhite, night];
}

/// A navigation target inside the Mushaf. [surahNumber]/[ayahNumber] are set
/// when the source knows them (surah index, juz/hizb start, bookmark) so the
/// reader can select the right surah on pages that contain several.
class MushafPosition {
  final int page;
  final int? surahNumber;
  final int? ayahNumber;

  const MushafPosition(this.page, {this.surahNumber, this.ayahNumber});
}

String toArabicDigits(int number) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return number.toString().split('').map((c) => digits[int.parse(c)]).join();
}

/// Renders structured Gharib Al-Quran word-meaning pairs or Tafsir paragraph.
Widget buildStudyContent({
  required String rawText,
  required bool isGharib,
  Color accentColor = AppColors.emerald,
}) {
  if (!isGharib) {
    return Text(
      rawText,
      textDirection: TextDirection.rtl,
      style: const TextStyle(
        fontSize: 15.5,
        height: 1.85,
        color: AppColors.textPrimary,
      ),
    );
  }

  final pairs = QuranTafsirRepository.parseGharibWords(rawText);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: pairs.map((pair) {
      if (pair.word.isEmpty) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            pair.meaning,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.7,
              color: AppColors.textPrimary,
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accentColor.withValues(alpha: 0.35)),
              ),
              child: Text(
                pair.word,
                style: TextStyle(
                  fontFamily: 'UthmanicHafs',
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  pair.meaning,
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.65,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList(),
  );
}

/// Bottom sheet displaying all Gharib Al-Quran / Tafsir / Asbab entries for a full Mushaf page.
class MushafPageStudySheet extends ConsumerStatefulWidget {
  final int pageNumber;
  final List<MushafAyahItem> pageAyahs;
  final QuranStudySource initialSource;

  const MushafPageStudySheet({
    super.key,
    required this.pageNumber,
    required this.pageAyahs,
    this.initialSource = QuranStudySource.gharibMuyassar,
  });

  @override
  ConsumerState<MushafPageStudySheet> createState() =>
      _MushafPageStudySheetState();
}

class _MushafPageStudySheetState extends ConsumerState<MushafPageStudySheet> {
  late QuranStudySource _source;

  @override
  void initState() {
    super.initState();
    _source = widget.initialSource;
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(quranTafsirRepositoryProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Material(
          // Material (not a coloured Container) so ListTile ink is visible.
          color: AppColors.cardBg,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Row(
                  children: [
                    const Icon(Icons.menu_book_rounded,
                        color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'غريب القرآن وتفسير الصفحة ${toArabicDigits(widget.pageNumber)}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            _source.fullTitle,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.goldDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: QuranStudySource.values.map((s) {
                    final selected = s == _source;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(
                          s.shortLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: selected
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                        selected: selected,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        onSelected: (_) => setState(() => _source = s),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              Expanded(
                child: FutureBuilder<List<QuranStudyEntry>>(
                  key: ValueKey('${_source.name}_${widget.pageNumber}'),
                  future: repo.getEntriesForPage(_source, widget.pageAyahs),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child:
                            CircularProgressIndicator(color: AppColors.primary),
                      );
                    }
                    final entries = snapshot.data ?? [];
                    if (entries.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _source == QuranStudySource.asbabNuzul
                                ? 'لا توجد روايات أسباب نزول مدوّنة لآيات هذه الصفحة في كتاب الواحدي.'
                                : 'لا توجد كلمات مدوّنة لآيات هذه الصفحة في هذا المصدر.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.all(14),
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, idx) {
                        final entry = entries[idx];
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFCF5),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.gold.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'سورة ${entry.surahName} — آية ${toArabicDigits(entry.ayahNumber)}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              buildStudyContent(
                                rawText: entry.rawText,
                                isGharib: _source.isGharib,
                                accentColor:
                                    _source == QuranStudySource.gharibSiraj
                                        ? AppColors.goldDark
                                        : AppColors.emerald,
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Bottom sheet opened when tapping an Ayah inside the Mushaf:
/// Shows the Ayah + inline 4-source Gharib/Tafsir/Asbab + Audio/Copy/Bookmark actions.
class MushafAyahStudySheet extends ConsumerStatefulWidget {
  final AyahModel ayah;
  final int surahNumber;
  final String surahName;
  final String reciterName;
  final bool isPlayingThis;
  final VoidCallback onTogglePlay;
  final VoidCallback onCopy;
  final VoidCallback onBookmark;

  const MushafAyahStudySheet({
    super.key,
    required this.ayah,
    required this.surahNumber,
    required this.surahName,
    required this.reciterName,
    required this.isPlayingThis,
    required this.onTogglePlay,
    required this.onCopy,
    required this.onBookmark,
  });

  @override
  ConsumerState<MushafAyahStudySheet> createState() =>
      _MushafAyahStudySheetState();
}

class _MushafAyahStudySheetState extends ConsumerState<MushafAyahStudySheet> {
  QuranStudySource _source = QuranStudySource.gharibMuyassar;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(quranTafsirRepositoryProvider);
    final ayahText = widget.ayah.getUthmaniTextForSurah(widget.surahNumber);

    return DraggableScrollableSheet(
      initialChildSize: 0.66,
      minChildSize: 0.42,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Material(
          // Material (not a coloured Container) so ListTile ink is visible.
          color: AppColors.cardBg,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'سورة ${widget.surahName} • الآية ${toArabicDigits(widget.ayah.numberInSurah)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    Text(
                      'ص ${toArabicDigits(widget.ayah.page)} • ج ${toArabicDigits(widget.ayah.juz)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.goldDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              // Quick Action Buttons Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: widget.onTogglePlay,
                        icon: Icon(
                          widget.isPlayingThis
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 18,
                          color: AppColors.emerald,
                        ),
                        label: Text(
                          widget.isPlayingThis ? 'إيقاف' : 'استماع',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: widget.onBookmark,
                        icon: const Icon(
                          Icons.bookmark_add_outlined,
                          size: 18,
                          color: AppColors.goldDark,
                        ),
                        label: const Text(
                          'علامة',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: widget.onCopy,
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text(
                          'نسخ',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              // Selected Ayah Card
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFCF3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  ayahText,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'UthmanicHafs',
                    fontSize: 19,
                    height: 1.8,
                    color: Color(0xFF171410),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // 4-Source Switcher
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: QuranStudySource.values.map((s) {
                    final selected = s == _source;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(
                          s.shortLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: selected
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                        selected: selected,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        onSelected: (_) => setState(() => _source = s),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const Divider(height: 12),
              Expanded(
                child: FutureBuilder<String?>(
                  key: ValueKey(
                      '${_source.name}_${widget.surahNumber}_${widget.ayah.numberInSurah}'),
                  future: repo.getEntry(
                    _source,
                    widget.surahNumber,
                    widget.ayah.numberInSurah,
                  ),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child:
                            CircularProgressIndicator(color: AppColors.primary),
                      );
                    }
                    final text = snapshot.data;
                    return ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      children: [
                        Text(
                          _source.fullTitle,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.goldDark,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (text == null || text.isEmpty)
                          Text(
                            _source == QuranStudySource.asbabNuzul
                                ? 'لم يرد سبب نزول خاص لهذه الآية في كتاب الواحدي.'
                                : 'لا توجد كلمات غريبة مدوّنة لهذه الآية في هذا المصدر — جرّب «التفسير الميسر» أو «السراج في الغريب».',
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          )
                        else
                          buildStudyContent(
                            rawText: text,
                            isGharib: _source.isGharib,
                            accentColor: _source == QuranStudySource.gharibSiraj
                                ? AppColors.goldDark
                                : AppColors.emerald,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 3-tab quick index sheet: السور (114) | الأجزاء (30) | الأحزاب (60) / صفحة
class MushafIndexSheet extends ConsumerStatefulWidget {
  final int currentPage;
  final ValueChanged<MushafPosition> onSelectPosition;
  final int initialTab;

  const MushafIndexSheet({
    super.key,
    required this.currentPage,
    required this.onSelectPosition,
    this.initialTab = 0,
  });

  @override
  ConsumerState<MushafIndexSheet> createState() => _MushafIndexSheetState();
}

class _MushafIndexSheetState extends ConsumerState<MushafIndexSheet> {
  final _pageController = TextEditingController();
  String? _pageError;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _submitPage(String val) {
    final p = QuranNumberInput.parseInt(val);
    if (p == null || p < 1 || p > 604) {
      setState(() => _pageError = 'من ١ إلى ٦٠٤');
      return;
    }
    setState(() => _pageError = null);
    Navigator.pop(context);
    widget.onSelectPosition(MushafPosition(p));
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(quranTextRepositoryProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return DefaultTabController(
          length: 3,
          initialIndex: widget.initialTab,
          child: Material(
            // Material (not a coloured Container) so ListTile ink is visible.
            color: AppColors.cardBg,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      const Icon(Icons.menu_book_outlined,
                          color: AppColors.primary),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'فهرس مصحف المدينة',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: TextField(
                          controller: _pageController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.go,
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'صفحة ١-٦٠٤',
                            errorText: _pageError,
                            errorStyle: const TextStyle(fontSize: 10),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 8),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.arrow_circle_left_outlined,
                                  size: 20),
                              tooltip: 'انتقال إلى الصفحة',
                              onPressed: () =>
                                  _submitPage(_pageController.text),
                            ),
                          ),
                          onChanged: (_) {
                            if (_pageError != null) {
                              setState(() => _pageError = null);
                            }
                          },
                          onSubmitted: _submitPage,
                        ),
                      ),
                    ],
                  ),
                ),
                const TabBar(
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorColor: AppColors.primary,
                  tabs: [
                    Tab(text: 'السور (١١٤)'),
                    Tab(text: 'الأجزاء (٣٠)'),
                    Tab(text: 'الأحزاب (٦٠)'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // 1. Surahs
                      ListView.separated(
                        controller: scrollController,
                        itemCount: QuranData.surahs.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final s = QuranData.surahs[idx];
                          final isHere = s.startPage <= widget.currentPage &&
                              (idx == QuranData.surahs.length - 1 ||
                                  QuranData.surahs[idx + 1].startPage >
                                      widget.currentPage);
                          return ListTile(
                            dense: true,
                            tileColor: isHere
                                ? AppColors.primary.withValues(alpha: 0.08)
                                : null,
                            leading: CircleAvatar(
                              radius: 15,
                              backgroundColor:
                                  AppColors.primary.withValues(alpha: 0.1),
                              child: Text(
                                toArabicDigits(s.number),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            title: Text(
                              'سورة ${s.nameArabic}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              '${s.revelationTypeArabic} • ${toArabicDigits(s.ayahCount)} آية',
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: Text(
                              'ص ${toArabicDigits(s.startPage)}',
                              style: const TextStyle(
                                color: AppColors.goldDark,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onSelectPosition(MushafPosition(
                                s.startPage,
                                surahNumber: s.number,
                                ayahNumber: 1,
                              ));
                            },
                          );
                        },
                      ),

                      // 2. Juz
                      FutureBuilder<List<JuzStartInfo>>(
                        future: repo.getJuzStarts(),
                        builder: (context, snapshot) {
                          final list = snapshot.data ?? [];
                          if (list.isEmpty) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          return ListView.separated(
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final j = list[idx];
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 15,
                                  backgroundColor:
                                      AppColors.gold.withValues(alpha: 0.18),
                                  child: Text(
                                    toArabicDigits(j.juz),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.goldDark,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  'الجزء ${toArabicDigits(j.juz)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  'سورة ${j.surahName} • آية ${toArabicDigits(j.ayahNumber)}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                trailing: Text(
                                  'ص ${toArabicDigits(j.page)}',
                                  style: const TextStyle(
                                    color: AppColors.emerald,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  widget.onSelectPosition(MushafPosition(
                                    j.page,
                                    surahNumber: j.surahNumber,
                                    ayahNumber: j.ayahNumber,
                                  ));
                                },
                              );
                            },
                          );
                        },
                      ),

                      // 3. Hizb
                      FutureBuilder<List<HizbStartInfo>>(
                        future: repo.getHizbStarts(),
                        builder: (context, snapshot) {
                          final list = snapshot.data ?? [];
                          if (list.isEmpty) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          return ListView.separated(
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final h = list[idx];
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 15,
                                  backgroundColor:
                                      AppColors.emerald.withValues(alpha: 0.12),
                                  child: Text(
                                    toArabicDigits(h.hizb),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.emerald,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  'الحزب ${toArabicDigits(h.hizb)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  'سورة ${h.surahName} • آية ${toArabicDigits(h.ayahNumber)}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                trailing: Text(
                                  'ص ${toArabicDigits(h.page)}',
                                  style: const TextStyle(
                                    color: AppColors.goldDark,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  widget.onSelectPosition(MushafPosition(
                                    h.page,
                                    surahNumber: h.surahNumber,
                                    ayahNumber: h.ayahNumber,
                                  ));
                                },
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Offline full-text Quran search sheet across all 6,236 ayahs.
class MushafSearchSheet extends ConsumerStatefulWidget {
  final ValueChanged<QuranSearchResult> onSelectResult;

  const MushafSearchSheet({super.key, required this.onSelectResult});

  @override
  ConsumerState<MushafSearchSheet> createState() => _MushafSearchSheetState();
}

class _MushafSearchSheetState extends ConsumerState<MushafSearchSheet> {
  final _controller = TextEditingController();
  List<QuranSearchResult> _results = const [];
  bool _searching = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    if (query.trim().length < 2) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _searching = true);
    final res =
        await ref.read(quranTextRepositoryProvider).searchAyahs(query);
    if (!mounted) return;
    setState(() {
      _results = res;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Material(
          // Material (not a coloured Container) so ListTile ink is visible.
          color: AppColors.cardBg,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'ابحث في آيات القرآن الكريم (بدون تشكيل)...',
                    prefixIcon:
                        const Icon(Icons.search, color: AppColors.primary),
                    suffixIcon: _controller.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _controller.clear();
                              _runSearch('');
                            },
                          )
                        : null,
                  ),
                  onChanged: _runSearch,
                ),
              ),
              if (_searching)
                const LinearProgressIndicator(color: AppColors.primary),
              Expanded(
                child: _results.isEmpty
                    ? Center(
                        child: Text(
                          _controller.text.trim().length < 2
                              ? 'اكتب كلمتين أو حرفين فأكثر للبحث الفوري في المصحف'
                              : 'لا توجد آيات مطابقة لـ «${_controller.text.trim()}»',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.5,
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: _results.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final r = _results[idx];
                          return ListTile(
                            title: Text(
                              r.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(
                                fontFamily: 'UthmanicHafs',
                                fontSize: 16,
                                height: 1.7,
                              ),
                            ),
                            subtitle: Text(
                              'سورة ${r.surahName} • آية ${toArabicDigits(r.ayahNumber)} • صفحة ${toArabicDigits(r.page)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.goldDark,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onSelectResult(r);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Bookmarks management sheet for saved Mushaf pages.
class MushafBookmarksSheet extends ConsumerWidget {
  final ValueChanged<MushafPosition> onSelectPosition;

  const MushafBookmarksSheet({super.key, required this.onSelectPosition});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookmarks = ref.watch(mushafBookmarksProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(Icons.bookmarks_outlined, color: AppColors.goldDark),
                SizedBox(width: 8),
                Text(
                  'العلامات المرجعية المحفوظة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (bookmarks.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'لا توجد علامات محفوظة بعد.\nاضغط على أيقونة العلامة أعلى صفحة المصحف لحفظ موضع قراءتك.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: bookmarks.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final b = bookmarks[idx];
                    return ListTile(
                      leading: const Icon(Icons.bookmark_rounded,
                          color: AppColors.goldDark),
                      title: Text(
                        'سورة ${b.surahName} — صفحة ${toArabicDigits(b.page)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      subtitle: Text(
                        'الآية ${toArabicDigits(b.ayahNumber)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: AppColors.error, size: 20),
                        onPressed: () => ref
                            .read(mushafBookmarksProvider.notifier)
                            .removePage(b.page),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        onSelectPosition(MushafPosition(
                          b.page,
                          surahNumber: b.surahNumber,
                          ayahNumber: b.ayahNumber,
                        ));
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
