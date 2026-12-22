import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_tafsir_repository.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/log_reading_dialog.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/mushaf_sheets.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';
import 'package:islamic_daily_tracker/features/quran/services/quran_audio_service.dart';

class SurahDetailScreen extends ConsumerStatefulWidget {
  /// The surah the user explicitly opened. When the initial page shows more
  /// than one surah, this one is selected (if it is on that page).
  final SurahInfo surah;
  final int? initialPage;

  /// Optional ayah (within [surah]) to select initially, e.g. from a search
  /// result or a bookmark.
  final int? initialAyah;
  final bool openGharibOnLoad;

  const SurahDetailScreen({
    super.key,
    required this.surah,
    this.initialPage,
    this.initialAyah,
    this.openGharibOnLoad = false,
  });

  @override
  ConsumerState<SurahDetailScreen> createState() => _SurahDetailScreenState();
}

class _SurahDetailScreenState extends ConsumerState<SurahDetailScreen> {
  late SurahInfo _currentSurah;
  late int _currentPage;
  late PageController _pageController;

  double _fontSize = 20.5;
  bool _showOverlay = false;
  bool _autoFitPage = true;
  bool _highlightGharib = true;
  MushafThemePalette _palette = MushafThemePalette.madinah;
  bool _didAutoOpenGharib = false;

  final QuranAudioService _audioService = QuranAudioService();
  bool _isPlaying = false;
  bool _isLoadingAudio = false;
  int _currentPlayingAyah = 1;

  /// Target of a programmatic navigation (index / search / bookmark), used to
  /// pick the right surah and ayah when the page change is reported.
  ({int page, int? surahNumber, int? ayahNumber})? _pendingTarget;

  /// True until the surah/ayah were resolved against the loaded page data.
  bool _needsInitialSync = true;

  @override
  void initState() {
    super.initState();
    _currentPage = (widget.initialPage ?? widget.surah.startPage).clamp(1, 604);
    _currentSurah = widget.surah;
    _currentPlayingAyah = widget.initialAyah ?? 1;
    _pendingTarget = (
      page: _currentPage,
      surahNumber: widget.surah.number,
      ayahNumber: widget.initialAyah,
    );
    _pageController = PageController(initialPage: _currentPage - 1);
    final pages = ref.read(allQuranPagesProvider).valueOrNull;
    if (pages != null) {
      _applyPageSelection(_currentPage, pages);
      _needsInitialSync = false;
    }

    _audioService.onAyahChanged = (ayahNum) {
      if (!mounted) return;
      setState(() => _currentPlayingAyah = ayahNum);
    };

    _audioService.onPlaybackStateChanged = (playing) {
      if (!mounted) return;
      setState(() {
        _isPlaying = playing;
        _isLoadingAudio = _audioService.isLoading;
      });
    };

    _audioService.onError = (msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 3),
        ),
      );
    };
  }

  @override
  void dispose() {
    _audioService.stop();
    // The audio service is a singleton: drop callbacks that capture this State.
    _audioService.onAyahChanged = null;
    _audioService.onPlaybackStateChanged = null;
    _audioService.onError = null;
    _pageController.dispose();
    super.dispose();
  }

  static SurahInfo _surahByNumber(int number) => QuranData.surahs.firstWhere(
    (s) => s.number == number,
    orElse: () => QuranData.surahs.first,
  );

  /// Resolves which surah/ayah is "current" for [page] (must be called inside
  /// setState or before the first build).
  ///
  /// - If a programmatic target for this page names a surah present on the
  ///   page, that surah (and ayah) wins.
  /// - Otherwise the surah of the first ayah shown on the page is used.
  /// - When the surah changes (or audio isn't playing) the selected ayah is
  ///   reset to the first ayah of that surah on the page, so bookmarks and
  ///   playback start from what the user is looking at.
  void _applyPageSelection(int page, Map<int, List<MushafAyahItem>>? pages) {
    // Only consume the pending target when its page is reached (animated
    // jumps report intermediate pages first).
    final pending = _pendingTarget?.page == page ? _pendingTarget : null;
    if (pending != null) _pendingTarget = null;
    _currentPage = page;

    final items = pages?[page] ?? const <MushafAyahItem>[];
    if (items.isEmpty) {
      // Page data not loaded yet: best effort based on surah start pages.
      final fallback = pending?.surahNumber != null
          ? _surahByNumber(pending!.surahNumber!)
          : QuranData.surahs.lastWhere(
              (s) => s.startPage <= page,
              orElse: () => QuranData.surahs.first,
            );
      if (fallback.number != _currentSurah.number) {
        _currentSurah = fallback;
        _currentPlayingAyah = pending?.ayahNumber ?? 1;
      } else if (pending?.ayahNumber != null) {
        _currentPlayingAyah = pending!.ayahNumber!;
      }
      return;
    }

    MushafAyahItem? pick;
    final prefSurah = pending?.surahNumber;
    final prefAyah = pending?.ayahNumber;
    if (prefSurah != null) {
      for (final it in items) {
        if (it.surahNumber == prefSurah &&
            (prefAyah == null || it.ayah.numberInSurah == prefAyah)) {
          pick = it;
          break;
        }
      }
      if (pick == null && prefAyah != null) {
        for (final it in items) {
          if (it.surahNumber == prefSurah) {
            pick = it;
            break;
          }
        }
      }
    }
    final explicit = pick != null;
    pick ??= items.first;

    final surahChanged = pick.surahNumber != _currentSurah.number;
    _currentSurah = _surahByNumber(pick.surahNumber);
    if (explicit || surahChanged || !_isPlaying) {
      _currentPlayingAyah = pick.ayah.numberInSurah;
    }
  }

  /// Ayah to store in a bookmark for the current page: the selected ayah if
  /// it is on this page, otherwise the first ayah of the current surah here.
  int _bookmarkAyahFor(Map<int, List<MushafAyahItem>> pagesMap) {
    final items = pagesMap[_currentPage] ?? const <MushafAyahItem>[];
    final ofSurah = items
        .where((i) => i.surahNumber == _currentSurah.number)
        .toList();
    if (ofSurah.isEmpty) return _currentPlayingAyah;
    if (ofSurah.any((i) => i.ayah.numberInSurah == _currentPlayingAyah)) {
      return _currentPlayingAyah;
    }
    return ofSurah.first.ayah.numberInSurah;
  }

  void _goToPage(
    int pageNumber, {
    bool animate = true,
    int? surahNumber,
    int? ayahNumber,
  }) {
    final target = pageNumber.clamp(1, 604);
    final idx = target - 1;
    final pages = ref.read(allQuranPagesProvider).valueOrNull;
    final pageWillChange = target != _currentPage;
    setState(() {
      final targetInfo = (
        page: target,
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
      );
      _pendingTarget = targetInfo;
      _applyPageSelection(target, pages);
      // Keep the target pending so the onPageChanged fired by the controller
      // (only when the page actually changes) resolves the same selection.
      _pendingTarget = pageWillChange ? targetInfo : null;
    });
    if (_pageController.hasClients) {
      if (animate) {
        _pageController.animateToPage(
          idx,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      } else {
        _pageController.jumpToPage(idx);
      }
    }
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await _audioService.pause();
    } else {
      await _audioService.playAyah(
        surahNumber: _currentSurah.number,
        ayahNumber: _currentPlayingAyah,
        totalAyahs: _currentSurah.ayahCount,
      );
    }
  }

  Future<void> _playSpecificAyah(int surahNumber, int ayahNumber) async {
    final sInfo = QuranData.surahs.firstWhere(
      (s) => s.number == surahNumber,
      orElse: () => _currentSurah,
    );
    setState(() {
      _currentSurah = sInfo;
      _currentPlayingAyah = ayahNumber;
    });
    await _audioService.playAyah(
      surahNumber: sInfo.number,
      ayahNumber: ayahNumber,
      totalAyahs: sInfo.ayahCount,
    );
  }

  static String _getJuzArabicName(int juz) {
    const juzNames = [
      'الأول',
      'الثاني',
      'الثالث',
      'الرابع',
      'الخامس',
      'السادس',
      'السابع',
      'الثامن',
      'التاسع',
      'العاشر',
      'الحادي عشر',
      'الثاني عشر',
      'الثالث عشر',
      'الرابع عشر',
      'الخامس عشر',
      'السادس عشر',
      'السابع عشر',
      'الثامن عشر',
      'التاسع عشر',
      'العشرون',
      'الحادي والعشرون',
      'الثاني والعشرون',
      'الثالث والعشرون',
      'الرابع والعشرون',
      'الخامس والعشرون',
      'السادس والعشرون',
      'السابع والعشرون',
      'الثامن والعشرون',
      'التاسع والعشرون',
      'الثلاثون',
    ];
    if (juz >= 1 && juz <= 30) return juzNames[juz - 1];
    return toArabicDigits(juz);
  }

  @override
  Widget build(BuildContext context) {
    final actions = ref.read(quranActionsProvider);
    final allPagesAsync = ref.watch(allQuranPagesProvider);
    final gharibReady = ref.watch(gharibPreloadProvider).hasValue;
    final bookmarks = ref.watch(mushafBookmarksProvider);
    final isCurrentBookmarked = bookmarks.any((b) => b.page == _currentPage);

    return Scaffold(
      backgroundColor: _palette.outerBg,
      body: Stack(
        children: [
          allPagesAsync.when(
            data: (pagesMap) {
              if (_needsInitialSync) {
                _needsInitialSync = false;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  setState(() {
                    _pendingTarget = (
                      page: _currentPage,
                      surahNumber: _currentSurah.number,
                      ayahNumber: widget.initialAyah,
                    );
                    _applyPageSelection(_currentPage, pagesMap);
                  });
                });
              }
              if (widget.openGharibOnLoad && !_didAutoOpenGharib) {
                _didAutoOpenGharib = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    _openPageStudySheet(pagesMap[_currentPage] ?? []);
                  }
                });
              }

              return Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: 604,
                  onPageChanged: (index) {
                    final pageNum = index + 1;
                    setState(() => _applyPageSelection(pageNum, pagesMap));
                  },
                  itemBuilder: (context, index) {
                    final pageNumber = index + 1;
                    final pageAyahs = pagesMap[pageNumber] ?? [];
                    return _buildMushafPage(
                      pageNumber: pageNumber,
                      pageAyahs: pageAyahs,
                      gharibReady: gharibReady,
                      isBookmarked: bookmarks.any((b) => b.page == pageNumber),
                    );
                  },
                ),
              );
            },
            loading: () => Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: _palette.accent),
                  const SizedBox(height: 16),
                  Text(
                    'جاري فتح مصحف المدينة المنورة...',
                    style: TextStyle(
                      fontFamily: 'UthmanicHafs',
                      fontSize: 18,
                      color: _palette.textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            error: (err, _) => Center(child: Text('خطأ في تحميل المصحف: $err')),
          ),

          if (_showOverlay)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _buildTopOverlayBar(
                actions: actions,
                pagesMap: allPagesAsync.value ?? const {},
                isBookmarked: isCurrentBookmarked,
              ),
            ),

          if (_showOverlay)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _buildBottomOverlayBar(
                pagesMap: allPagesAsync.value ?? const {},
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMushafPage({
    required int pageNumber,
    required List<MushafAyahItem> pageAyahs,
    required bool gharibReady,
    required bool isBookmarked,
  }) {
    final int juz = pageAyahs.isNotEmpty ? pageAyahs.first.ayah.juz : 1;
    final int hizb = pageAyahs.isNotEmpty
        ? ((pageAyahs.first.ayah.hizbQuarter - 1) ~/ 4) + 1
        : 1;
    final String surahName = pageAyahs.isNotEmpty
        ? pageAyahs.first.cleanSurahName
        : _currentSurah.nameArabic;
    final isOpeningPage = pageNumber == 1 || pageNumber == 2;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _showOverlay = !_showOverlay),
      child: SafeArea(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          decoration: BoxDecoration(
            color: _palette.pageBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _palette.borderOuter, width: 2.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: _palette.isDark ? 0.35 : 0.08,
                ),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Container(
            margin: const EdgeInsets.all(3.0),
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _palette.borderInner, width: 1.0),
            ),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Madinah Page Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _headerPill('سُورَةُ $surahName'),
                        Text(
                          '۞',
                          style: TextStyle(
                            fontSize: 14,
                            color: _palette.accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _headerPill(
                          'الجُزْءُ ${_getJuzArabicName(juz)} • الحِزْبُ ${toArabicDigits(hizb)}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Divider(height: 1, color: _palette.divider, thickness: 1),
                    const SizedBox(height: 4),

                    // Mushaf Body (smart page fit so normal pages fit without scrolling)
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final fittedFont = _autoFitPage
                              ? _computePageFontSize(
                                  pageAyahs: pageAyahs,
                                  maxHeight: constraints.maxHeight,
                                  maxWidth: constraints.maxWidth,
                                  isOpeningPage: isOpeningPage,
                                )
                              : _fontSize;

                          final content = _buildPageAyahsContent(
                            pageAyahs: pageAyahs,
                            isOpeningPage: isOpeningPage,
                            gharibReady: gharibReady,
                            fontSize: fittedFont,
                          );

                          if (_autoFitPage) {
                            return Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.center,
                                child: SizedBox(
                                  width: constraints.maxWidth,
                                  child: content,
                                ),
                              ),
                            );
                          }

                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsets.only(
                              top: isOpeningPage ? 16 : 2,
                              bottom: 12,
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: isOpeningPage
                                    ? (constraints.maxHeight * 0.72)
                                    : 0,
                              ),
                              child: Center(child: content),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 3),
                    Divider(height: 1, color: _palette.divider, thickness: 1),
                    const SizedBox(height: 3),

                    // Madinah Page Footer
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'اضغط بالشاشة للأدوات',
                          style: TextStyle(
                            fontSize: 9.0,
                            color: _palette.badgeText.withValues(alpha: 0.65),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: _palette.badgeBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _palette.borderOuter.withValues(
                                alpha: 0.5,
                              ),
                            ),
                          ),
                          child: Text(
                            '— ${toArabicDigits(pageNumber)} —',
                            style: TextStyle(
                              fontFamily: 'UthmanicHafs',
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _palette.badgeText,
                            ),
                          ),
                        ),
                        Text(
                          gharibReady
                              ? 'رقم الآية لغريب القرآن'
                              : 'مصحف المدينة',
                          style: TextStyle(
                            fontSize: 9.0,
                            color: _palette.badgeText.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                // Ribbon badge when bookmarked
                if (isBookmarked)
                  Positioned(
                    top: -2,
                    left: 6,
                    child: Icon(
                      Icons.bookmark_rounded,
                      color: AppColors.error.withValues(alpha: 0.9),
                      size: 26,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: _palette.badgeBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _palette.borderOuter.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'UthmanicHafs',
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: _palette.badgeText,
        ),
      ),
    );
  }

  double _computePageFontSize({
    required List<MushafAyahItem> pageAyahs,
    required double maxHeight,
    required double maxWidth,
    required bool isOpeningPage,
  }) {
    if (isOpeningPage) return 22.0;
    // Strip combining marks when estimating visual width
    final totalChars = pageAyahs.fold<int>(0, (sum, item) {
      final clean = item.ayah
          .getUthmaniTextForSurah(item.surahNumber)
          .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '');
      return sum + clean.length + 3;
    });
    final surahStarts = pageAyahs
        .where((e) => e.ayah.numberInSurah == 1)
        .length;
    final usableHeight = (maxHeight - surahStarts * 76.0).clamp(240.0, 900.0);
    // Target ~15 visual lines on a full Madinah page
    final area = usableHeight * maxWidth;
    final approx = area / (totalChars.clamp(180, 1200) * 1.18);
    final computed = approx > 0 ? math.sqrt(approx) : _fontSize;
    return computed.clamp(15.5, 22.5);
  }

  Widget _buildPageAyahsContent({
    required List<MushafAyahItem> pageAyahs,
    required bool isOpeningPage,
    required bool gharibReady,
    required double fontSize,
  }) {
    if (pageAyahs.isEmpty) return const SizedBox.shrink();

    final tafsirRepo = ref.read(quranTafsirRepositoryProvider);
    final widgets = <Widget>[];
    List<MushafAyahItem> segment = [];
    int? currentSegmentSurah;
    int? prevQuarter;

    void flushSegment() {
      if (segment.isEmpty) return;
      final spans = <InlineSpan>[];

      for (final item in segment) {
        final ayah = item.ayah;
        final displayText = ayah.getUthmaniTextForSurah(item.surahNumber);
        final isPlaying =
            _isPlaying &&
            item.surahNumber == _currentSurah.number &&
            ayah.numberInSurah == _currentPlayingAyah;
        final hasGharib =
            _highlightGharib &&
            gharibReady &&
            tafsirRepo.hasGharibCached(item.surahNumber, ayah.numberInSurah);

        // Mark new Hizb quarter inline
        if (prevQuarter != null && ayah.hizbQuarter != prevQuarter) {
          spans.add(
            TextSpan(
              text: ' ۞ ',
              style: TextStyle(
                fontSize: fontSize * 0.85,
                color: _palette.accent,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }
        prevQuarter = ayah.hizbQuarter;

        // No TapGestureRecognizer on ayah text so a single tap ANYWHERE toggles the overlay cleanly!
        spans.add(
          TextSpan(
            text: displayText,
            style: TextStyle(
              backgroundColor: isPlaying
                  ? AppColors.emerald.withValues(alpha: 0.25)
                  : Colors.transparent,
              decoration: hasGharib
                  ? TextDecoration.underline
                  : TextDecoration.none,
              decorationStyle: TextDecorationStyle.dotted,
              decorationColor: _palette.accent.withValues(alpha: 0.4),
              decorationThickness: 0.9,
            ),
          ),
        );

        if (ayah.sajda) {
          spans.add(
            TextSpan(
              text: ' ۩',
              style: TextStyle(
                fontSize: fontSize * 0.9,
                color: AppColors.emerald,
              ),
            ),
          );
        }

        // Ornate Madinah Ayah End Medallion (tap medallion to open Gharib/Tafsir/Audio sheet)
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: GestureDetector(
              onTap: () => _openAyahStudySheet(
                ayah,
                item.surahNumber,
                item.cleanSurahName,
              ),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                padding: const EdgeInsets.symmetric(
                  horizontal: 4.5,
                  vertical: 0.5,
                ),
                decoration: BoxDecoration(
                  shape: BoxShape.rectangle,
                  borderRadius: BorderRadius.circular(14),
                  color: isPlaying
                      ? AppColors.emerald
                      : hasGharib
                      ? _palette.accent.withValues(alpha: 0.16)
                      : _palette.badgeBg,
                  border: Border.all(
                    color: isPlaying ? AppColors.emerald : _palette.borderOuter,
                    width: 1.0,
                  ),
                ),
                child: Text(
                  toArabicDigits(ayah.numberInSurah),
                  style: TextStyle(
                    fontFamily: 'UthmanicHafs',
                    fontSize: (fontSize * 0.54).clamp(9.5, 15.0),
                    fontWeight: FontWeight.bold,
                    height: 1.15,
                    color: isPlaying ? Colors.white : _palette.badgeText,
                  ),
                ),
              ),
            ),
          ),
        );
        spans.add(const TextSpan(text: ' '));
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: RichText(
            textAlign: isOpeningPage ? TextAlign.center : TextAlign.justify,
            textDirection: TextDirection.rtl,
            text: TextSpan(
              style: TextStyle(
                fontFamily: 'UthmanicHafs',
                fontSize: fontSize,
                height: isOpeningPage ? 2.1 : 1.88,
                color: _palette.textColor,
              ),
              children: spans,
            ),
          ),
        ),
      );
      segment = [];
    }

    for (final item in pageAyahs) {
      if (item.ayah.numberInSurah == 1) {
        flushSegment();
        final sInfo = QuranData.surahs.firstWhere(
          (s) => s.number == item.surahNumber,
          orElse: () => _currentSurah,
        );
        widgets.add(_buildSurahPlaque(sInfo));
        widgets.add(const SizedBox(height: 6));
        if (item.surahNumber != 1 && item.surahNumber != 9) {
          widgets.add(_buildBasmalaPlaque());
          widgets.add(const SizedBox(height: 6));
        }
        currentSegmentSurah = item.surahNumber;
      } else if (currentSegmentSurah != null &&
          currentSegmentSurah != item.surahNumber) {
        flushSegment();
        currentSegmentSurah = item.surahNumber;
      }
      segment.add(item);
    }
    flushSegment();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }

  Widget _buildSurahPlaque(SurahInfo surah) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: _palette.bannerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _palette.borderOuter, width: 1.6),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _palette.borderInner, width: 0.9),
        ),
        child: Row(
          children: [
            Text(
              '﴿${toArabicDigits(surah.number)}﴾',
              style: TextStyle(
                fontFamily: 'UthmanicHafs',
                color: _palette.borderInner,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    'سُورَةُ ${surah.nameArabic}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'UthmanicHafs',
                      color: _palette.bannerText,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${surah.revelationTypeArabic} • آيَاتُهَا ${toArabicDigits(surah.ayahCount)}',
                    style: TextStyle(
                      fontFamily: 'UthmanicHafs',
                      color: _palette.borderInner,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '۞',
              style: TextStyle(color: _palette.borderInner, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBasmalaPlaque() {
    return Center(
      child: Text(
        'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'UthmanicHafs',
          fontSize: _fontSize + 2,
          color: _palette.isDark
              ? _palette.borderInner
              : const Color(0xFF143C29),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildTopOverlayBar({
    required QuranActions actions,
    required Map<int, List<MushafAyahItem>> pagesMap,
    required bool isBookmarked,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primaryDark.withValues(alpha: 0.96),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: AppColors.goldLight),
              onPressed: () => Navigator.pop(context),
            ),
            Expanded(
              child: InkWell(
                onTap: _openIndexSheet,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'سورة ${_currentSurah.nameArabic}',
                            style: const TextStyle(
                              color: AppColors.goldLight,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(
                          Icons.arrow_drop_down,
                          color: AppColors.goldLight,
                          size: 18,
                        ),
                      ],
                    ),
                    Text(
                      'صفحة ${toArabicDigits(_currentPage)} من ٦٠٤',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              icon: const Icon(
                Icons.auto_stories_rounded,
                color: AppColors.goldLight,
              ),
              tooltip: 'غريب القرآن والتفسير للصفحة',
              onPressed: () =>
                  _openPageStudySheet(pagesMap[_currentPage] ?? []),
            ),
            IconButton(
              icon: const Icon(
                Icons.search_rounded,
                color: AppColors.goldLight,
              ),
              tooltip: 'بحث في القرآن الكريم',
              onPressed: _openSearchSheet,
            ),
            IconButton(
              icon: const Icon(
                Icons.palette_outlined,
                color: AppColors.goldLight,
              ),
              tooltip: 'المظهر وحجم الخط',
              onPressed: _showAppearanceSheet,
            ),
            IconButton(
              icon: Icon(
                isBookmarked
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_add_outlined,
                color: isBookmarked ? Colors.amber : AppColors.goldLight,
              ),
              tooltip: 'حفظ العلامة المرجعية',
              onPressed: () async {
                final page = _currentPage;
                final surah = _currentSurah;
                final ayahNum = _bookmarkAyahFor(pagesMap);
                await ref
                    .read(mushafBookmarksProvider.notifier)
                    .toggleBookmark(
                      page: page,
                      surahNumber: surah.number,
                      surahName: surah.nameArabic,
                      ayahNumber: ayahNum,
                    );
                if (!isBookmarked) {
                  await actions.updateLastPosition(
                    surahNumber: surah.number,
                    surahName: surah.nameArabic,
                    ayahNumber: ayahNum,
                  );
                }
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isBookmarked
                          ? 'تمت إزالة العلامة من صفحة ${toArabicDigits(page)}'
                          : 'تم حفظ صفحة ${toArabicDigits(page)} (سورة ${surah.nameArabic}، الآية ${toArabicDigits(ayahNum)}) في العلامات',
                    ),
                    backgroundColor: AppColors.primary,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomOverlayBar({
    required Map<int, List<MushafAyahItem>> pagesMap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        border: Border(
          top: BorderSide(color: AppColors.gold.withValues(alpha: 0.4)),
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 8,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    tooltip: 'الصفحة السابقة',
                    onPressed: () => _goToPage(_currentPage - 1),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3.5,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 6,
                        ),
                      ),
                      child: Slider(
                        value: _currentPage.toDouble(),
                        min: 1.0,
                        max: 604.0,
                        activeColor: AppColors.primary,
                        inactiveColor: AppColors.beigeDark,
                        onChanged: (val) =>
                            _goToPage(val.toInt(), animate: false),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    tooltip: 'الصفحة التالية',
                    onPressed: () => _goToPage(_currentPage + 1),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (_) => LogReadingDialog(
                              initialSurahNumber: _currentSurah.number,
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_task_rounded, size: 15),
                        label: const Text(
                          'تسجيل',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryDark,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _openPageStudySheet(pagesMap[_currentPage] ?? []),
                        icon: const Icon(
                          Icons.menu_book_rounded,
                          size: 15,
                          color: AppColors.goldDark,
                        ),
                        label: const Text(
                          'غريب القرآن',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.goldDark,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.gold),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: InkWell(
                            onTap: _showReciterPicker,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.mic_none_rounded,
                                    size: 15,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 2),
                                  Flexible(
                                    child: Text(
                                      _audioService.selectedReciter.nameArabic,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.skip_previous_rounded,
                            size: 20,
                            color: AppColors.primary,
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _audioService.previousAyah(),
                        ),
                        InkWell(
                          onTap: _togglePlayPause,
                          customBorder: const CircleBorder(),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: const BoxDecoration(
                              color: AppColors.emerald,
                              shape: BoxShape.circle,
                            ),
                            child: _isLoadingAudio
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    _isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.skip_next_rounded,
                            size: 20,
                            color: AppColors.primary,
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _audioService.nextAyah(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openIndexSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MushafIndexSheet(
        currentPage: _currentPage,
        onSelectPosition: (pos) => _goToPage(
          pos.page,
          animate: false,
          surahNumber: pos.surahNumber,
          ayahNumber: pos.ayahNumber,
        ),
      ),
    );
  }

  void _openSearchSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MushafSearchSheet(
        onSelectResult: (r) => _goToPage(
          r.page,
          animate: false,
          surahNumber: r.surahNumber,
          ayahNumber: r.ayahNumber,
        ),
      ),
    );
  }

  void _openPageStudySheet(List<MushafAyahItem> pageAyahs) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          MushafPageStudySheet(pageNumber: _currentPage, pageAyahs: pageAyahs),
    );
  }

  void _openAyahStudySheet(AyahModel ayah, int surahNumber, String surahName) {
    final isPlayingThis =
        _isPlaying &&
        surahNumber == _currentSurah.number &&
        ayah.numberInSurah == _currentPlayingAyah;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => MushafAyahStudySheet(
        ayah: ayah,
        surahNumber: surahNumber,
        surahName: surahName,
        reciterName: _audioService.selectedReciter.nameArabic,
        isPlayingThis: isPlayingThis,
        onTogglePlay: () {
          Navigator.pop(sheetCtx);
          if (isPlayingThis) {
            _audioService.pause();
          } else {
            _playSpecificAyah(surahNumber, ayah.numberInSurah);
          }
        },
        onCopy: () {
          Navigator.pop(sheetCtx);
          final text =
              '${ayah.getUthmaniTextForSurah(surahNumber)} ﴿${ayah.numberInSurah}﴾ [سورة $surahName]';
          Clipboard.setData(ClipboardData(text: text));
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم نسخ الآية الكريمة إلى الحافظة'),
              backgroundColor: AppColors.primary,
              duration: Duration(seconds: 2),
            ),
          );
        },
        onBookmark: () async {
          Navigator.pop(sheetCtx);
          final updated = await ref
              .read(mushafBookmarksProvider.notifier)
              .setBookmark(
                page: ayah.page,
                surahNumber: surahNumber,
                surahName: surahName,
                ayahNumber: ayah.numberInSurah,
              );
          await ref
              .read(quranActionsProvider)
              .updateLastPosition(
                surahNumber: surahNumber,
                surahName: surahName,
                ayahNumber: ayah.numberInSurah,
              );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                updated
                    ? 'تم تحديث علامة صفحة ${toArabicDigits(ayah.page)} إلى الآية ${toArabicDigits(ayah.numberInSurah)} من سورة $surahName'
                    : 'تم حفظ الآية ${toArabicDigits(ayah.numberInSurah)} من سورة $surahName (ص ${toArabicDigits(ayah.page)}) كعلامة توقف',
              ),
              backgroundColor: AppColors.primary,
            ),
          );
        },
      ),
    );
  }

  void _showAppearanceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'المظهر وحجم خط مصحف المدينة',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: MushafThemePalette.all.map((p) {
                        final selected = p.key == _palette.key;
                        return ChoiceChip(
                          label: Text(
                            p.label,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: selected ? Colors.white : p.textColor,
                            ),
                          ),
                          selected: selected,
                          selectedColor: AppColors.primary,
                          backgroundColor: p.pageBg,
                          side: BorderSide(color: p.borderOuter),
                          onSelected: (_) {
                            setSheetState(() => _palette = p);
                            setState(() => _palette = p);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _palette.pageBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _palette.borderOuter),
                        ),
                        child: Text(
                          'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                          style: TextStyle(
                            fontFamily: 'UthmanicHafs',
                            fontSize: _fontSize,
                            color: _palette.textColor,
                          ),
                        ),
                      ),
                    ),
                    Slider(
                      value: _fontSize,
                      min: 16.0,
                      max: 32.0,
                      divisions: 16,
                      activeColor: AppColors.primary,
                      label: '${_fontSize.toInt()}',
                      onChanged: (val) {
                        setSheetState(() {
                          _fontSize = val;
                          _autoFitPage = false;
                        });
                        setState(() {
                          _fontSize = val;
                          _autoFitPage = false;
                        });
                      },
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'ملاءمة الصفحة تلقائياً (بدون تمرير)',
                        style: TextStyle(fontSize: 13.5),
                      ),
                      value: _autoFitPage,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) {
                        setSheetState(() => _autoFitPage = val);
                        setState(() => _autoFitPage = val);
                      },
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'تمييز الآيات التي فيها غريب القرآن',
                        style: TextStyle(fontSize: 13.5),
                      ),
                      subtitle: const Text(
                        'يضع خطاً منقطاً خفيفاً تحت الآيات المشروحة في غريب القرآن',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: _highlightGharib,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) {
                        setSheetState(() => _highlightGharib = val);
                        setState(() => _highlightGharib = val);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showReciterPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  'اختر القارئ المفضل',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 8),
              ...QuranAudioService.availableReciters.map((r) {
                final isSelected = r.id == _audioService.selectedReciter.id;
                return ListTile(
                  leading: Icon(
                    Icons.mic_none_rounded,
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                  title: Text(
                    r.nameArabic,
                    style: TextStyle(
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(Icons.check_circle, color: AppColors.emerald)
                      : null,
                  onTap: () {
                    _audioService.setReciter(r);
                    setState(() {});
                    Navigator.pop(context);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }
}
