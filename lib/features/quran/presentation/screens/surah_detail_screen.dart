import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_tafsir_repository.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/log_reading_dialog.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/widgets/mushaf_sheets.dart';
import 'package:islamic_daily_tracker/features/quran/providers/quran_providers.dart';
import 'package:islamic_daily_tracker/features/quran/services/quran_audio_service.dart';
import 'package:islamic_daily_tracker/features/quran/services/quran_library_bootstrap.dart';
import 'package:quran_library/quran_library.dart' as ql;

/// The Mushaf reader.
///
/// Pages are rendered page-exact by `quran_library` (QPC v4 fonts, Madinah
/// layout). Everything around the page is ours: the tap overlay (surah title,
/// index, search, bookmarks, appearance), our reciter audio, our bookmarks
/// repository, the daily wird log and the غريب/tafsir sheets.
///
/// The library's own top bar, tab bar, audio bar, display-mode bar and the
/// Tasmeeʿ (microphone) controls are all hidden.
class SurahDetailScreen extends ConsumerStatefulWidget {
  /// The surah the user explicitly opened. When the initial page shows more
  /// than one surah, this one is selected (if it is on that page).
  final SurahInfo surah;

  /// Page to open when no [initialAyah] is given (e.g. "go to page N").
  final int? initialPage;

  /// Optional ayah (within [surah]) to open and highlight, e.g. from a search
  /// result, a bookmark or the last reading position.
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
  /// Kept for the whole session (not persisted).
  static MushafThemePalette _sessionPalette = MushafThemePalette.madinah;

  late SurahInfo _currentSurah;
  late int _currentPage;
  late int _currentAyah;
  late final QuranActions _actions;

  bool _ready = false;
  Object? _initError;
  bool _showOverlay = false;

  /// Short "tap for tools" hint shown after the Mushaf opens.
  bool _showHint = false;
  Timer? _hintTimer;
  DateTime _lastOverlayToggle = DateTime.fromMillisecondsSinceEpoch(0);
  MushafThemePalette _palette = _sessionPalette;

  final QuranAudioService _audioService = QuranAudioService();
  bool _isPlaying = false;
  bool _isLoadingAudio = false;

  /// Ayah briefly highlighted after a navigation (unique number).
  int? _flashUq;
  Timer? _flashTimer;

  /// Target of a programmatic navigation (index / search / bookmark), used to
  /// pick the right surah and ayah when the page change is reported.
  ({int page, int? surahNumber, int? ayahNumber})? _pendingTarget;

  /// Cached library view: rebuilt only when what it shows changes, so
  /// toggling our overlay never rebuilds the Mushaf pages.
  Widget? _libraryView;
  Object? _libraryViewKey;

  @override
  void initState() {
    super.initState();
    _actions = ref.read(quranActionsProvider);
    _currentSurah = widget.surah;
    _currentAyah = widget.initialAyah ?? 1;
    _currentPage = (widget.initialPage ?? widget.surah.startPage).clamp(1, 604);

    _audioService.onAyahChanged = (ayahNum) {
      if (!mounted) return;
      setState(() => _currentAyah = ayahNum);
      _followRecitation();
    };
    _audioService.onPlaybackStateChanged = (playing) {
      if (!mounted) return;
      setState(() {
        _isPlaying = playing;
        _isLoadingAudio = _audioService.isLoading;
      });
      _syncHighlights();
    };
    _audioService.onError = (msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 3),
        ),
      );
    };

    // Our text data backs the غريب/tafsir sheets; start loading it now.
    ref.read(quranAyahIndexProvider);
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      await QuranLibraryBootstrap.ensureInitialized();
    } catch (e) {
      if (mounted) setState(() => _initError = e);
      return;
    }
    if (!mounted) return;

    final ayah = widget.initialAyah;
    final page = ayah != null
        ? QuranLibraryBootstrap.pageOfAyah(widget.surah.number, ayah) ??
              _currentPage
        : widget.initialPage != null
        ? _currentPage
        : QuranLibraryBootstrap.pageOfAyah(widget.surah.number, 1) ??
              _currentPage;

    // Creates the library's page controller at the right page before the
    // page view is built (no visible jump).
    ql.QuranLibrary().jumpToPage(page);
    setState(() {
      _ready = true;
      _initError = null;
      _pendingTarget = (
        page: page,
        surahNumber: widget.surah.number,
        ayahNumber: ayah,
      );
      _applyPageSelection(page);
      _showHint = true;
    });
    _hintTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => _showHint = false);
    });
    if (ayah != null) {
      _flash(QuranLibraryBootstrap.ayahUniqueNumber(widget.surah.number, ayah));
    }
    if (widget.openGharibOnLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openPageStudySheet();
      });
    }
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _hintTimer?.cancel();
    _audioService.stop();
    // The audio service is a singleton: drop callbacks that capture this State.
    _audioService.onAyahChanged = null;
    _audioService.onPlaybackStateChanged = null;
    _audioService.onError = null;
    if (_ready) {
      QuranLibraryBootstrap.setHighlights(const [], page: _currentPage);
      QuranLibraryBootstrap.clearSelection();
      // Remember where the user stopped (shown as "آخر موضع").
      unawaited(
        _actions
            .updateLastPosition(
              surahNumber: _currentSurah.number,
              surahName: _currentSurah.nameArabic,
              ayahNumber: _currentAyah,
            )
            .catchError((Object _) {}),
      );
    }
    super.dispose();
  }

  static SurahInfo _surahByNumber(int number) => QuranData.surahs.firstWhere(
    (s) => s.number == number,
    orElse: () => QuranData.surahs.first,
  );

  /// Resolves which surah/ayah is "current" for [page] (call inside
  /// setState or before the first build).
  ///
  /// - If a programmatic target for this page names a surah present on the
  ///   page, that surah (and ayah) wins.
  /// - Otherwise the surah of the first ayah shown on the page is used.
  /// - When the surah changes (or audio isn't playing) the selected ayah is
  ///   reset to the first ayah of that surah on the page, so bookmarks and
  ///   playback start from what the user is looking at.
  void _applyPageSelection(int page) {
    // Only consume the pending target when its page is reached.
    final pending = _pendingTarget?.page == page ? _pendingTarget : null;
    if (pending != null) _pendingTarget = null;
    _currentPage = page;

    final items = QuranLibraryBootstrap.ayahsOnPage(page);
    if (items.isEmpty) {
      final fallback = pending?.surahNumber != null
          ? _surahByNumber(pending!.surahNumber!)
          : QuranData.surahs.lastWhere(
              (s) => s.startPage <= page,
              orElse: () => QuranData.surahs.first,
            );
      if (fallback.number != _currentSurah.number) {
        _currentSurah = fallback;
        _currentAyah = pending?.ayahNumber ?? 1;
      } else if (pending?.ayahNumber != null) {
        _currentAyah = pending!.ayahNumber!;
      }
      return;
    }

    ({int surah, int ayah})? pick;
    final prefSurah = pending?.surahNumber;
    final prefAyah = pending?.ayahNumber;
    if (prefSurah != null) {
      for (final it in items) {
        if (it.surah == prefSurah &&
            (prefAyah == null || it.ayah == prefAyah)) {
          pick = it;
          break;
        }
      }
      if (pick == null && prefAyah != null) {
        for (final it in items) {
          if (it.surah == prefSurah) {
            pick = it;
            break;
          }
        }
      }
    }
    final explicit = pick != null;
    pick ??= items.first;

    final surahChanged = pick.surah != _currentSurah.number;
    _currentSurah = _surahByNumber(pick.surah);
    if (explicit || surahChanged || !_isPlaying) {
      _currentAyah = pick.ayah;
    }
  }

  void _onLibraryPageChanged(int index) {
    if (!mounted) return;
    final page = index + 1;
    if (page == _currentPage && _pendingTarget == null) return;
    setState(() => _applyPageSelection(page));
  }

  /// Navigates inside the open reader (index / search / bookmarks).
  void _goTo(MushafPosition pos) {
    final surah = pos.surahNumber;
    final ayah = pos.ayahNumber;
    final page =
        (surah != null && ayah != null
            ? QuranLibraryBootstrap.pageOfAyah(surah, ayah)
            : null) ??
        pos.page.clamp(1, 604);
    _goToPage(page, surahNumber: surah, ayahNumber: ayah);
    if (surah != null && ayah != null) {
      _flash(QuranLibraryBootstrap.ayahUniqueNumber(surah, ayah));
    }
  }

  void _goToPage(int pageNumber, {int? surahNumber, int? ayahNumber}) {
    final target = pageNumber.clamp(1, 604);
    final pageWillChange = target != _currentPage;
    final targetInfo = (
      page: target,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
    );
    setState(() {
      _pendingTarget = targetInfo;
      _applyPageSelection(target);
      // Keep the target pending so the page-change callback (fired only when
      // the page actually changes) resolves the same selection.
      _pendingTarget = pageWillChange ? targetInfo : null;
    });
    if (pageWillChange) ql.QuranLibrary().jumpToPage(target);
  }

  // ---------------------------------------------------------------------------
  // Highlights & audio
  // ---------------------------------------------------------------------------

  int get _currentUq => QuranLibraryBootstrap.ayahUniqueNumber(
    _currentSurah.number,
    _currentAyah,
  );

  void _flash(int uq) {
    _flashTimer?.cancel();
    _flashUq = uq;
    _syncHighlights();
    _flashTimer = Timer(const Duration(seconds: 3), () {
      _flashUq = null;
      if (mounted) _syncHighlights();
    });
  }

  void _syncHighlights() {
    if (!_ready) return;
    QuranLibraryBootstrap.setHighlights([
      ?_flashUq,
      if (_isPlaying || _isLoadingAudio) _currentUq,
    ], page: _currentPage);
  }

  /// Keeps the recited ayah visible: turns the page when recitation moves on.
  void _followRecitation() {
    _syncHighlights();
    if (!_ready) return;
    final page = QuranLibraryBootstrap.pageOfAyah(
      _currentSurah.number,
      _currentAyah,
    );
    if (page != null && page != _currentPage) {
      _goToPage(
        page,
        surahNumber: _currentSurah.number,
        ayahNumber: _currentAyah,
      );
    }
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await _audioService.pause();
    } else {
      QuranLibraryBootstrap.pauseLibraryAudio();
      await _audioService.playAyah(
        surahNumber: _currentSurah.number,
        ayahNumber: _currentAyah,
        totalAyahs: _currentSurah.ayahCount,
      );
    }
  }

  Future<void> _playSpecificAyah(int surahNumber, int ayahNumber) async {
    final sInfo = _surahByNumber(surahNumber);
    setState(() {
      _currentSurah = sInfo;
      _currentAyah = ayahNumber;
    });
    QuranLibraryBootstrap.pauseLibraryAudio();
    await _audioService.playAyah(
      surahNumber: sInfo.number,
      ayahNumber: ayahNumber,
      totalAyahs: sInfo.ayahCount,
    );
  }

  // ---------------------------------------------------------------------------
  // Bookmarks
  // ---------------------------------------------------------------------------

  /// Bookmarks whose ayah is on the current page (or saved for this page).
  List<MushafBookmark> _bookmarksOnPage(List<MushafBookmark> all) {
    final onPage = QuranLibraryBootstrap.ayahsOnPage(_currentPage)
        .map((a) => (a.surah, a.ayah))
        .toSet();
    return all
        .where(
          (b) =>
              b.page == _currentPage ||
              onPage.contains((b.surahNumber, b.ayahNumber)),
        )
        .toList();
  }

  /// Ayah to store in a bookmark for the current page: the selected ayah if
  /// it is on this page, otherwise the first ayah of the current surah here.
  int _bookmarkAyah() {
    final ofSurah = QuranLibraryBootstrap.ayahsOnPage(_currentPage)
        .where((a) => a.surah == _currentSurah.number)
        .toList();
    if (ofSurah.isEmpty) return _currentAyah;
    if (ofSurah.any((a) => a.ayah == _currentAyah)) return _currentAyah;
    return ofSurah.first.ayah;
  }

  Future<void> _togglePageBookmark(List<MushafBookmark> onPage) async {
    final notifier = ref.read(mushafBookmarksProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final page = _currentPage;
    final surah = _currentSurah;
    if (onPage.isNotEmpty) {
      for (final b in onPage) {
        await notifier.removePage(b.page);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('تمت إزالة العلامة من صفحة ${toArabicDigits(page)}'),
          backgroundColor: AppColors.primary,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    final ayahNum = _bookmarkAyah();
    await notifier.setBookmark(
      page: page,
      surahNumber: surah.number,
      surahName: surah.nameArabic,
      ayahNumber: ayahNum,
    );
    await _actions.updateLastPosition(
      surahNumber: surah.number,
      surahName: surah.nameArabic,
      ayahNumber: ayahNum,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'تم حفظ صفحة ${toArabicDigits(page)} (سورة ${surah.nameArabic}، الآية ${toArabicDigits(ayahNum)}) في العلامات',
        ),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Overlay
  // ---------------------------------------------------------------------------

  /// Page taps can be reported twice by the library (word span + page
  /// gesture); ignore the duplicate so a tap always toggles exactly once.
  void _toggleOverlay() {
    final now = DateTime.now();
    if (now.difference(_lastOverlayToggle) <
        const Duration(milliseconds: 350)) {
      return;
    }
    _lastOverlayToggle = now;
    if (mounted) {
      setState(() {
        _showOverlay = !_showOverlay;
        _showHint = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = ref.watch(mushafBookmarksProvider);
    final onPage = _ready
        ? _bookmarksOnPage(bookmarks)
        : const <MushafBookmark>[];

    return Scaffold(
      backgroundColor: _palette.outerBg,
      body: Stack(
        children: [
          Positioned.fill(child: _buildBody(bookmarks)),
          _AnimatedOverlay(
            visible: _showOverlay && _ready,
            alignment: Alignment.topCenter,
            child: _buildTopBar(
              isBookmarked: onPage.isNotEmpty,
              onPage: onPage,
            ),
          ),
          _AnimatedOverlay(
            visible: _showOverlay && _ready,
            alignment: Alignment.bottomCenter,
            child: _buildBottomBar(),
          ),
          if (_ready)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: SafeArea(
                top: false,
                child: IgnorePointer(
                  child: Center(
                    child: AnimatedOpacity(
                      opacity: _showHint ? 1 : 0,
                      duration: const Duration(milliseconds: 250),
                      child: _showHint
                          ? _HintPill(
                              key: const ValueKey('mushaf_hint'),
                              text:
                                  'سورة ${_currentSurah.nameArabic} • اضغط على الصفحة لإظهار الأدوات',
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(List<MushafBookmark> bookmarks) {
    if (_initError != null) {
      return _ReaderMessage(
        palette: _palette,
        icon: FontAwesomeIcons.triangleExclamation,
        text: 'تعذر فتح المصحف. حاول مرة أخرى.',
        action: TextButton.icon(
          key: const ValueKey('mushaf_retry'),
          onPressed: () {
            setState(() => _initError = null);
            _prepare();
          },
          icon: const FaIcon(FontAwesomeIcons.rotateRight, size: 16),
          label: const Text('إعادة المحاولة'),
        ),
        onBack: () => Navigator.maybePop(context),
      );
    }
    if (!_ready) {
      return _ReaderMessage(
        palette: _palette,
        text: 'جاري فتح المصحف…',
        loading: true,
        onBack: () => Navigator.maybePop(context),
      );
    }

    // Orientation: the basmala size below depends on it.
    final viewKey = (
      _palette.key,
      Object.hashAll(bookmarks),
      MediaQuery.orientationOf(context),
    );
    if (_libraryView == null || _libraryViewKey != viewKey) {
      _libraryViewKey = viewKey;
      _libraryView = _buildLibraryView(bookmarks);
    }
    return _libraryView!;
  }

  Widget _buildLibraryView(List<MushafBookmark> bookmarks) {
    final p = _palette;
    final bookmarked = {
      for (final b in bookmarks) (b.surahNumber, b.ayahNumber),
    };
    final headerColor = p.badgeText;
    final pageBasmala = ql.BasmalaStyle.downloadFonts(
      isDark: p.isDark,
      context: context,
    );
    return KeyedSubtree(
      key: const ValueKey('mushaf_library_view'),
      // Mushaf pages are laid out line-for-line like the printed page; the
      // system text scale would break that layout (users zoom with a pinch
      // instead). Our overlay outside this subtree still follows it.
      child: MediaQuery.withNoTextScaling(
        child: ql.QuranLibraryScreen(
          parentContext: context,
          isDark: p.isDark,
          appLanguageCode: 'ar',
          initialDisplayMode: ql.QuranDisplayMode.defaultMode,
          // Our overlay replaces all of the library's chrome.
          useDefaultAppBar: false,
          isShowTabBar: false,
          isShowAudioSlider: false,
          isShowDisplayModeBar: false,
          // Tasmeeʿ (recitation checking) needs the microphone: disabled.
          isShowTasmeeControl: false,
          topBarStyle: ql.QuranTopBarStyle.defaults(
            isDark: p.isDark,
            context: context,
          ).copyWith(showTasmeeButton: false),
          // A tap anywhere toggles our tools; long-press opens our ayah sheet.
          enableWordSelection: false,
          onPagePress: _toggleOverlay,
          onPageChanged: _onLibraryPageChanged,
          onAyahLongPress: (_, ayah) => _openAyahStudySheetFor(ayah),
          backgroundColor: p.pageBg,
          textColor: p.textColor,
          ayahIconColor: p.accent,
          ayahSelectedBackgroundColor: AppColors.emerald.withValues(
            alpha: 0.18,
          ),
          bookmarksColor: AppColors.gold.withValues(alpha: 0.35),
          showAyahBookmarkedIcon: true,
          isAyahBookmarked: (a) {
            final s =
                a.surahNumber ??
                QuranLibraryBootstrap.surahAyahFromUnique(a.ayahUQNumber).surah;
            return bookmarked.contains((s, a.ayahNumber));
          },
          // Keep the library's page metrics: a style without them falls back
          // to size 50, wider than the ayah lines, and shrinks the whole page.
          basmalaStyle: ql.BasmalaStyle(
            basmalaColor: p.textColor,
            basmalaFontSize: pageBasmala.basmalaFontSize,
            verticalPadding: pageBasmala.verticalPadding,
          ),
          topBottomQuranStyle:
              ql.TopBottomQuranStyle.defaults(
                isDark: p.isDark,
                context: context,
              ).copyWith(
                surahNameColor: headerColor,
                juzTextColor: headerColor,
                hizbTextColor: headerColor,
                pageNumberColor: headerColor,
                sajdaNameColor: AppColors.emerald,
              ),
          circularProgressWidget: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: p.accent,
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar({
    required bool isBookmarked,
    required List<MushafBookmark> onPage,
  }) {
    final juz = _juzOfPage(_currentPage);
    return Material(
      color: AppColors.primaryDark.withValues(alpha: 0.97),
      elevation: 3,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              _BarIconButton(
                key: const ValueKey('mushaf_back'),
                icon: FontAwesomeIcons.arrowRight,
                tooltip: 'رجوع',
                onPressed: () => Navigator.maybePop(context),
              ),
              Expanded(
                child: InkWell(
                  key: const ValueKey('mushaf_title'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: _openIndexSheet,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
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
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.goldLight,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const FaIcon(
                              FontAwesomeIcons.chevronDown,
                              size: 11,
                              color: AppColors.goldLight,
                            ),
                          ],
                        ),
                        Text(
                          juz != null
                              ? 'صفحة ${toArabicDigits(_currentPage)} • الجزء ${toArabicDigits(juz)}'
                              : 'صفحة ${toArabicDigits(_currentPage)} من ٦٠٤',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _BarIconButton(
                key: const ValueKey('mushaf_index'),
                icon: FontAwesomeIcons.listUl,
                tooltip: 'فهرس المصحف',
                onPressed: _openIndexSheet,
              ),
              _BarIconButton(
                key: const ValueKey('mushaf_search'),
                icon: FontAwesomeIcons.magnifyingGlass,
                tooltip: 'بحث في القرآن الكريم',
                onPressed: _openSearchSheet,
              ),
              _BarIconButton(
                key: const ValueKey('mushaf_appearance'),
                icon: FontAwesomeIcons.palette,
                tooltip: 'مظهر المصحف',
                onPressed: _showAppearanceSheet,
              ),
              _BarIconButton(
                key: const ValueKey('mushaf_bookmark'),
                icon: isBookmarked
                    ? FontAwesomeIcons.solidBookmark
                    : FontAwesomeIcons.bookmark,
                color: isBookmarked ? AppColors.gold : AppColors.goldLight,
                tooltip: isBookmarked
                    ? 'إزالة العلامة'
                    : 'حفظ العلامة المرجعية',
                onPressed: () => _togglePageBookmark(onPage),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int? _juzOfPage(int page) {
    if (!_ready) return null;
    try {
      final j = ql.QuranLibrary().getJuzByPageNumber(pageNumber: page).juz;
      return (j >= 1 && j <= 30) ? j : null;
    } catch (_) {
      return null;
    }
  }

  Widget _buildBottomBar() {
    return Material(
      color: AppColors.surface.withValues(alpha: 0.98),
      elevation: 6,
      shape: Border(
        top: BorderSide(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Page navigation. RTL: page 1 is on the right, so "previous"
              // points right and "next" points left, like turning the page.
              Row(
                children: [
                  _BarIconButton(
                    key: const ValueKey('mushaf_prev_page'),
                    icon: FontAwesomeIcons.chevronRight,
                    size: 16,
                    color: AppColors.primary,
                    tooltip: 'الصفحة السابقة',
                    onPressed: _currentPage > 1
                        ? () => _goToPage(_currentPage - 1)
                        : null,
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 7,
                        ),
                      ),
                      child: Slider(
                        key: const ValueKey('mushaf_page_slider'),
                        value: _currentPage.toDouble(),
                        min: 1.0,
                        max: 604.0,
                        activeColor: AppColors.primary,
                        inactiveColor: AppColors.beigeDark,
                        label: toArabicDigits(_currentPage),
                        divisions: 603,
                        onChanged: (val) => _goToPage(val.round()),
                      ),
                    ),
                  ),
                  _BarIconButton(
                    key: const ValueKey('mushaf_next_page'),
                    icon: FontAwesomeIcons.chevronLeft,
                    size: 16,
                    color: AppColors.primary,
                    tooltip: 'الصفحة التالية',
                    onPressed: _currentPage < 604
                        ? () => _goToPage(_currentPage + 1)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _buildPlayerRow(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('mushaf_log_reading'),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => LogReadingDialog(
                            initialSurahNumber: _currentSurah.number,
                          ),
                        );
                      },
                      icon: const FaIcon(
                        FontAwesomeIcons.solidCircleCheck,
                        size: 16,
                      ),
                      label: const Text(
                        'تسجيل',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('mushaf_gharib'),
                      onPressed: _openPageStudySheet,
                      icon: const FaIcon(
                        FontAwesomeIcons.bookOpen,
                        size: 16,
                        color: AppColors.goldDark,
                      ),
                      label: const Text(
                        'مكتبة التفسير',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.goldDark,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.gold),
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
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

  Widget _buildPlayerRow() {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const ValueKey('mushaf_reciter'),
              borderRadius: BorderRadius.circular(12),
              onTap: _showReciterPicker,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.solidHeadphones,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _audioService.selectedReciter.nameArabic,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          Text(
                            'سورة ${_currentSurah.nameArabic} • آية ${toArabicDigits(_currentAyah)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Media controls keep their universal left-to-right order.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BarIconButton(
                  key: const ValueKey('mushaf_prev_ayah'),
                  icon: FontAwesomeIcons.backwardStep,
                  size: 16,
                  color: AppColors.primary,
                  tooltip: 'الآية السابقة',
                  onPressed: () => _audioService.previousAyah(),
                ),
                Tooltip(
                  message: _isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                  child: InkWell(
                    key: const ValueKey('mushaf_play'),
                    onTap: _togglePlayPause,
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.emerald,
                        shape: BoxShape.circle,
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: _isLoadingAudio
                            ? const SizedBox(
                                key: ValueKey('loading'),
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : FaIcon(
                                _isPlaying
                                    ? FontAwesomeIcons.pause
                                    : FontAwesomeIcons.play,
                                key: ValueKey(_isPlaying),
                                color: Colors.white,
                                size: 18,
                              ),
                      ),
                    ),
                  ),
                ),
                _BarIconButton(
                  key: const ValueKey('mushaf_next_ayah'),
                  icon: FontAwesomeIcons.forwardStep,
                  size: 16,
                  color: AppColors.primary,
                  tooltip: 'الآية التالية',
                  onPressed: () => _audioService.nextAyah(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Sheets
  // ---------------------------------------------------------------------------

  void _openIndexSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          MushafIndexSheet(currentPage: _currentPage, onSelectPosition: _goTo),
    );
  }

  void _openSearchSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MushafSearchSheet(
        onSelectResult: (r) => _goTo(
          MushafPosition(
            r.page,
            surahNumber: r.surahNumber,
            ayahNumber: r.ayahNumber,
          ),
        ),
      ),
    );
  }

  Future<List<MushafAyahItem>> _pageItems(int page) async {
    final index = await ref.read(quranAyahIndexProvider.future);
    return [
      for (final a in QuranLibraryBootstrap.ayahsOnPage(page))
        ?index[QuranLibraryBootstrap.ayahUniqueNumber(a.surah, a.ayah)],
    ];
  }

  Future<void> _openPageStudySheet() async {
    final page = _currentPage;
    final items = await _pageItems(page);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MushafPageStudySheet(pageNumber: page, pageAyahs: items),
    );
  }

  Future<void> _openAyahStudySheetFor(ql.AyahModel libAyah) async {
    final uq = libAyah.ayahUQNumber;
    final index = await ref.read(quranAyahIndexProvider.future);
    final item = index[uq];
    if (!mounted || item == null) {
      QuranLibraryBootstrap.clearSelection();
      return;
    }
    setState(() {
      _currentSurah = _surahByNumber(item.surahNumber);
      _currentAyah = item.ayah.numberInSurah;
    });
    await _openAyahStudySheet(item.ayah, item.surahNumber, item.cleanSurahName);
    QuranLibraryBootstrap.clearSelection();
  }

  Future<void> _openAyahStudySheet(
    AyahModel ayah,
    int surahNumber,
    String surahName,
  ) {
    final isPlayingThis =
        _isPlaying &&
        surahNumber == _currentSurah.number &&
        ayah.numberInSurah == _currentAyah;

    return showModalBottomSheet(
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
          final messenger = ScaffoldMessenger.of(context);
          final page =
              QuranLibraryBootstrap.pageOfAyah(
                surahNumber,
                ayah.numberInSurah,
              ) ??
              ayah.page;
          final updated = await ref
              .read(mushafBookmarksProvider.notifier)
              .setBookmark(
                page: page,
                surahNumber: surahNumber,
                surahName: surahName,
                ayahNumber: ayah.numberInSurah,
              );
          await _actions.updateLastPosition(
            surahNumber: surahNumber,
            surahName: surahName,
            ayahNumber: ayah.numberInSurah,
          );
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                updated
                    ? 'تم تحديث علامة صفحة ${toArabicDigits(page)} إلى الآية ${toArabicDigits(ayah.numberInSurah)} من سورة $surahName'
                    : 'تم حفظ الآية ${toArabicDigits(ayah.numberInSurah)} من سورة $surahName (ص ${toArabicDigits(page)}) كعلامة توقف',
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
      showDragHandle: true,
      backgroundColor: AppColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final tajweed = ql.QuranLibrary().isTajweedEnabled;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'مظهر المصحف',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'قرّب إصبعين على الصفحة لتكبير الخط أو تصغيره.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: MushafThemePalette.all.map((p) {
                        final selected = p.key == _palette.key;
                        return ChoiceChip(
                          key: ValueKey('mushaf_palette_${p.key}'),
                          avatar: selected
                              ? FaIcon(
                                  FontAwesomeIcons.solidCircleCheck,
                                  size: 14,
                                  color: p.isDark
                                      ? p.accent
                                      : AppColors.primary,
                                )
                              : null,
                          label: Text(
                            p.label,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: p.textColor,
                            ),
                          ),
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: p.pageBg,
                          backgroundColor: p.pageBg,
                          side: BorderSide(
                            color: selected ? AppColors.primary : p.borderOuter,
                            width: selected ? 2 : 1,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onSelected: (_) {
                            _sessionPalette = p;
                            setSheetState(() {});
                            setState(() => _palette = p);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      key: const ValueKey('mushaf_tajweed_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('ألوان التجويد'),
                      subtitle: const Text(
                        'تلوين أحكام التجويد في صفحات المصحف',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: tajweed,
                      onChanged: (val) {
                        ql.QuranLibrary().setTajweedEnabled(val);
                        setSheetState(() {});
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
      showDragHandle: true,
      backgroundColor: AppColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    'اختر القارئ',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                ...QuranAudioService.availableReciters.map((r) {
                  final isSelected = r.id == _audioService.selectedReciter.id;
                  return ListTile(
                    key: ValueKey('reciter_${r.id}'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    selected: isSelected,
                    selectedTileColor: AppColors.primary.withValues(
                      alpha: 0.08,
                    ),
                    leading: FaIcon(
                      FontAwesomeIcons.solidHeadphones,
                      size: 18,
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
                        ? const FaIcon(
                            FontAwesomeIcons.solidCircleCheck,
                            size: 18,
                            color: AppColors.emerald,
                          )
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
          ),
        );
      },
    );
  }
}

/// Slides/fades a bar in from its edge (≤ 200 ms) without affecting layout.
class _AnimatedOverlay extends StatelessWidget {
  final bool visible;
  final Alignment alignment;
  final Widget child;

  const _AnimatedOverlay({
    required this.visible,
    required this.alignment,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final fromTop = alignment == Alignment.topCenter;
    return Positioned(
      top: fromTop ? 0 : null,
      bottom: fromTop ? null : 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : Offset(0, fromTop ? -0.3 : 0.3),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            // Not in the tree while hidden, so hidden texts can't be found.
            child: visible ? child : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _HintPill extends StatelessWidget {
  final String text;

  const _HintPill({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primaryDark.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FaIcon(
            FontAwesomeIcons.handPointer,
            size: 14,
            color: AppColors.goldLight,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarIconButton extends StatelessWidget {
  final FaIconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color color;
  final double size;

  const _BarIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color = AppColors.goldLight,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: FaIcon(
        icon,
        size: size,
        color: onPressed == null ? color.withValues(alpha: 0.35) : color,
      ),
    );
  }
}

class _ReaderMessage extends StatelessWidget {
  final MushafThemePalette palette;
  final String text;
  final bool loading;
  final FaIconData? icon;
  final Widget? action;
  final VoidCallback onBack;

  const _ReaderMessage({
    required this.palette,
    required this.text,
    required this.onBack,
    this.loading = false,
    this.icon,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (loading)
                    CircularProgressIndicator(color: palette.accent)
                  else if (icon != null)
                    FaIcon(icon, size: 32, color: palette.accent),
                  const SizedBox(height: 16),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: palette.textColor,
                    ),
                  ),
                  if (action != null) ...[const SizedBox(height: 8), action!],
                ],
              ),
            ),
          ),
          PositionedDirectional(
            top: 4,
            start: 4,
            child: IconButton(
              tooltip: 'رجوع',
              onPressed: onBack,
              icon: FaIcon(
                FontAwesomeIcons.arrowRight,
                size: 18,
                color: palette.textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
