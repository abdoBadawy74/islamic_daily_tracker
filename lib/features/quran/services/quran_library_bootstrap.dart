import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:quran_library/quran_library.dart' as ql;

/// One place that owns the `quran_library` lifecycle and the mapping between
/// our (surah, ayah) coordinates and the library's page-exact Mushaf.
///
/// `QuranLibrary.init()` opens GetStorage, parses the Qur'an data and
/// registers the GetX controllers. It is started a few seconds after the
/// first frame (see `main.dart`) so it never delays the splash, and the
/// reader awaits the same memoized future when it is opened earlier.
class QuranLibraryBootstrap {
  QuranLibraryBootstrap._();

  static Future<void>? _initFuture;
  static bool _ready = false;

  /// Whether the library finished initializing.
  static bool get isReady => _ready;

  /// Initializes the library once. Safe to call many times.
  static Future<void> ensureInitialized() {
    return _initFuture ??= _init();
  }

  static Future<void> _init() async {
    try {
      await ql.QuranLibrary.init();
      _ready = true;
    } catch (e) {
      // Allow a retry on the next call (e.g. from the reader's retry button).
      _initFuture = null;
      debugPrint('quran_library init failed: $e');
      rethrow;
    }
  }

  /// Starts [ensureInitialized] after [delay] without awaiting it, so the
  /// splash and the first screens stay responsive.
  static void warmUpLater({Duration delay = const Duration(seconds: 4)}) {
    Timer(delay, () {
      unawaited(ensureInitialized().catchError((Object _) {}));
    });
  }

  // ---------------------------------------------------------------------------
  // Pure coordinate helpers (no library state needed; unit tested).
  // ---------------------------------------------------------------------------

  static final List<int> _surahOffsets = () {
    final offsets = <int>[];
    var acc = 0;
    for (final s in QuranData.surahs) {
      offsets.add(acc);
      acc += s.ayahCount;
    }
    return offsets;
  }();

  /// Total number of ayahs (6236).
  static int get totalAyahs =>
      _surahOffsets.last + QuranData.surahs.last.ayahCount;

  /// The global ("unique") ayah number 1..6236 used by quran_library and by
  /// our bundled data (`AyahModel.number`). Out-of-range input is clamped.
  static int ayahUniqueNumber(int surahNumber, int ayahNumber) {
    final s = surahNumber.clamp(1, QuranData.surahs.length);
    final count = QuranData.surahs[s - 1].ayahCount;
    return _surahOffsets[s - 1] + ayahNumber.clamp(1, count);
  }

  /// Inverse of [ayahUniqueNumber].
  static ({int surah, int ayah}) surahAyahFromUnique(int unique) {
    final u = unique.clamp(1, totalAyahs);
    var lo = 0;
    var hi = _surahOffsets.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_surahOffsets[mid] < u) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return (surah: lo + 1, ayah: u - _surahOffsets[lo]);
  }

  // ---------------------------------------------------------------------------
  // Library-backed lookups (valid once [isReady]).
  // ---------------------------------------------------------------------------

  /// Page (1..604) of the library's Mushaf that shows the given ayah, or
  /// null when the library isn't ready / doesn't know the ayah.
  static int? pageOfAyah(int surahNumber, int ayahNumber) {
    if (!_ready) return null;
    try {
      final uq = ayahUniqueNumber(surahNumber, ayahNumber);
      final page = ql.QuranCtrl.instance.getAyahByUq(uq).page;
      return (page >= 1 && page <= 604) ? page : null;
    } catch (_) {
      return null;
    }
  }

  /// The ayahs rendered on [page] by the library, as (surah, ayah) pairs in
  /// reading order. Empty when the library isn't ready.
  static List<({int surah, int ayah})> ayahsOnPage(int page) {
    if (!_ready) return const [];
    try {
      final list = ql.QuranLibrary().getPageAyahsByPageNumber(
        pageNumber: page.clamp(1, 604),
      );
      return [
        for (final a in list)
          if (a.surahNumber != null)
            (surah: a.surahNumber!, ayah: a.ayahNumber)
          else
            surahAyahFromUnique(a.ayahUQNumber),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Highlights [uniqueNumbers] on the page (e.g. the ayah being recited or
  /// a navigation target) and repaints the visible pages around [page].
  static void setHighlights(Iterable<int> uniqueNumbers, {required int page}) {
    if (!_ready) return;
    final ctrl = ql.QuranCtrl.instance;
    final next = uniqueNumbers.toSet().toList()..sort();
    if (listEquals(next, ctrl.externallyHighlightedAyahs.toList())) return;
    ctrl.setExternalHighlights(next);
    ctrl.update([
      for (var i = page - 3; i <= page + 1; i++)
        if (i >= 0 && i < 604) 'selection_page_$i',
    ]);
  }

  /// Clears the library's own (long-press) ayah selection.
  static void clearSelection() {
    if (!_ready) return;
    ql.QuranCtrl.instance.clearSelection();
  }

  /// Pauses the library's internal player if it is playing, so our reciter
  /// audio never overlaps with it.
  static void pauseLibraryAudio() {
    if (!_ready) return;
    try {
      final player = ql.AudioCtrl.instance.state.audioPlayer;
      if (player.playing) unawaited(player.pause());
    } catch (_) {}
  }
}
