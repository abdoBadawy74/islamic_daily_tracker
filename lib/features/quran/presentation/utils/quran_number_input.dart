/// Number-input helpers for the Quran feature.
///
/// Kept local to the feature on purpose (a shared version may live in
/// core/utils later).
class QuranNumberInput {
  QuranNumberInput._();

  static const _arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  static const _easternArabicIndic = '۰۱۲۳۴۵۶۷۸۹';

  /// Converts Arabic-Indic (٠-٩) and Eastern Arabic-Indic (۰-۹) digits to
  /// ASCII digits and trims surrounding whitespace.
  static String normalizeDigits(String input) {
    final buf = StringBuffer();
    for (final ch in input.trim().split('')) {
      var idx = _arabicIndic.indexOf(ch);
      if (idx < 0) idx = _easternArabicIndic.indexOf(ch);
      buf.write(idx >= 0 ? idx.toString() : ch);
    }
    return buf.toString();
  }

  /// Parses an integer, accepting Arabic-Indic digits. Returns null when the
  /// input is empty or not a whole number.
  static int? parseInt(String? input) {
    if (input == null) return null;
    final s = normalizeDigits(input);
    if (s.isEmpty) return null;
    return int.tryParse(s);
  }
}
