/// Helpers for numeric input typed with Arabic-Indic (٠-٩) or
/// Persian/Urdu (۰-۹) digits.
class DigitUtils {
  DigitUtils._();

  /// Converts Arabic-Indic / Persian digits (and the Arabic minus/decimal
  /// signs) to ASCII, and trims whitespace.
  static String normalize(String input) {
    final buffer = StringBuffer();
    for (final rune in input.trim().runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(0x30 + rune - 0x0660); // Arabic-Indic
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(0x30 + rune - 0x06F0); // Persian / Urdu
      } else if (rune == 0x2212) {
        buffer.write('-'); // unicode minus
      } else if (rune == 0x066B ||
          rune == 0x066C ||
          rune == 0x200F ||
          rune == 0x200E) {
        // Arabic decimal/thousands separators and direction marks: drop marks,
        // keep decimal so it is rejected by int parsing below.
        if (rune == 0x066B) buffer.write('.');
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// Parses an integer in any supported digit set; null if invalid.
  static int? tryParseInt(String input) => int.tryParse(normalize(input));
}
