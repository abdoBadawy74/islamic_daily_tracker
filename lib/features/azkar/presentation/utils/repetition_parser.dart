/// Reads the repetition count written inside a dhikr text, e.g.
/// "(ثلاث مرات)" → 3, "(مائة مرة)" → 100. Defaults to 1.
class RepetitionParser {
  RepetitionParser._();

  static const _words = <String, int>{
    'ثلاثاً وثلاثين': 33,
    'ثلاثا وثلاثين': 33,
    'ثلاث وثلاثين': 33,
    'مائة': 100,
    'مئة': 100,
    'عشر': 10,
    'سبع': 7,
    'أربع': 4,
    'ثلاث': 3,
    'ثلاثاً': 3,
    'ثلاثا': 3,
    'مرتين': 2,
  };

  static final RegExp _bracketed = RegExp(r'[(\[]([^)\]]{0,40})[)\]]');

  static int parse(String text) {
    for (final m in _bracketed.allMatches(text)) {
      final inner = m.group(1)!.trim();
      // "أو مرة واحدة" etc. is an alternative, not the count.
      if (inner.startsWith('أو')) continue;
      final isCount = inner.contains('مر') || inner.startsWith('ثلاث');
      if (!isCount) continue;
      for (final e in _words.entries) {
        if (inner.startsWith(e.key)) return e.value;
      }
    }
    return 1;
  }
}
