/// Normalization helpers used by the Quran ayah search.
///
/// The Quran text shipped with the app is in Uthmani script (e.g. ٱلصَّلَوٰةَ,
/// إِبۡرَٰهِـۧمَ, ءَامَنُواْ), while users type in standard (imla'i) spelling
/// (الصلاة, إبراهيم, آمنوا). Both the index and the query are run through the
/// same functions so that they meet in the middle.
class ArabicSearchNormalizer {
  ArabicSearchNormalizer._();

  static const _marks = '\u064B-\u065F';

  // و + (optional harakat) + superscript alef  →  ا   (الصلوٰة → الصلاة)
  static final _wawSuperAlef = RegExp('و[$_marks]*\u0670');
  // ى + (optional harakat) + superscript alef  →  ى   (علىٰ → على)
  static final _yaaSuperAlef = RegExp('ى[$_marks]*\u0670');
  // Any remaining harakat and Quranic annotation marks.
  static final _diacritics =
      RegExp('[\u0610-\u061A$_marks\u06D6-\u06E6\u06E8-\u06ED\u0640\uFEFF]');
  static final _whitespace = RegExp(r'\s+');
  static final _doubleAlef = RegExp('ا{2,}');
  // Word-final "وه" (Uthmani ة written after و): used only for the
  // loose "skeleton" comparison.
  static final _finalWawHa = RegExp(r'(?<=\S)وه(?=\s|$)');

  /// Strict normalization: removes diacritics, unifies letter variants and
  /// turns the Uthmani superscript alef into a written alef.
  static String normalize(String input) {
    var s = input
        .replaceAll(_wawSuperAlef, 'ا')
        .replaceAll(_yaaSuperAlef, 'ى')
        .replaceAll('\u0670', 'ا')
        // small high yeh (إبرٰهـۧم, النبيـۧن) stands for a missing ي
        .replaceAll('\u06E7', 'ي')
        .replaceAll(_diacritics, '');

    s = s
        .replaceAll('ٱ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        // ءا (Uthmani ءَامَنُواْ / القرءان) → ا
        .replaceAll('ءا', 'ا')
        .replaceAll(_doubleAlef, 'ا')
        .replaceAll(_whitespace, ' ')
        .trim();
    return s;
  }

  /// Loose form used as a fallback: the strict form with every alef removed
  /// (and word-final وه folded to ه). This bridges spellings where Uthmani
  /// omits or adds an alef (الرحمٰن/الرحمن, هٰذا/هذا, الكتٰب/الكتاب,
  /// يسـَٔلون/يسألون, الصلوة/الصلاة).
  static String skeleton(String normalized) {
    return normalized
        .replaceAll('ا', '')
        .replaceAll(_finalWawHa, 'ه')
        .replaceAll(_whitespace, ' ')
        .trim();
  }
}
