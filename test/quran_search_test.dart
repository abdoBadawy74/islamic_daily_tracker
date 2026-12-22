import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/features/quran/data/arabic_search_normalizer.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';

void main() {
  group('ArabicSearchNormalizer', () {
    String n(String s) => ArabicSearchNormalizer.normalize(s);

    test('maps Uthmani salah/zakah/hayah (و + superscript alef) to alef', () {
      expect(n('ٱلصَّلَوٰةَ'), n('الصلاة'));
      expect(n('ٱلزَّكَوٰةَ'), n('الزكاة'));
      expect(n('ٱلۡحَيَوٰةِ'), n('الحياة'));
    });

    test('unifies alef/hamza forms, ta marbuta and alef maqsura', () {
      expect(n('إبراهيم'), 'ابراهيم');
      expect(n('أحمد'), 'احمد');
      expect(n('آمنوا'), 'امنوا');
      expect(n('رحمة'), 'رحمه');
      expect(n('موسى'), 'موسي');
      expect(n('مؤمن'), 'مومن');
      expect(n('سئل'), 'سيل');
    });

    test('handles Uthmani spellings', () {
      expect(n('إِبۡرَٰهِـۧمَ'), 'ابراهيم');
      expect(n('ءَامَنُواْ'), 'امنوا');
      expect(n('ٱلۡكِتَٰبُ'), 'الكتاب');
      expect(n('ٱلۡقُرۡءَانُ'), n('القرآن'));
      expect(n('عَلَىٰ'), n('على'));
    });

    test('strips tashkeel, Quranic marks and tatweel', () {
      expect(n('بِسۡمِ ٱللَّهِ'), 'بسم الله');
      expect(n('ٱلصَّلَوٰةَۗ'), 'الصلاه');
      expect(n('كـتـاب'), 'كتاب');
      expect(n('  a   b '), 'a b');
    });

    test('skeleton bridges omitted alefs and Uthmani وة', () {
      String sk(String s) => ArabicSearchNormalizer.skeleton(n(s));
      expect(sk('ٱلرَّحۡمَٰنِ'), sk('الرحمن'));
      expect(sk('هَٰذَا'), sk('هذا'));
      expect(sk('يَسۡـَٔلُونَكَ'), sk('يسألونك'));
      expect(sk('الصلوة'), sk('الصلاة'));
    });
  });

  group('QuranTextRepository search on real asset data', () {
    late QuranTextRepository repo;

    setUpAll(() {
      final json = File('assets/data/quran_uthmani.json').readAsStringSync();
      repo = QuranTextRepository.forTesting()..loadFromJsonString(json);
    });

    for (final q in [
      'الصلاة',
      'إبراهيم',
      'الكتاب',
      'آمنوا',
      'الزكاة',
      'الرحمن',
      'هذا',
      'الصلوة',
      'القرآن',
    ]) {
      test('"$q" returns many results', () {
        final results = repo.searchLoaded(q, limit: 1000);
        expect(results.length, greaterThan(10), reason: 'query: $q');
      });
    }

    test('exact (normalized) matches are ranked first', () {
      final results = repo.searchLoaded('الصلاة', limit: 1000);
      expect(
        ArabicSearchNormalizer.normalize(results.first.text),
        contains('الصلاه'),
      );
    });

    test('very short or empty queries return nothing', () {
      expect(repo.searchLoaded(''), isEmpty);
      expect(repo.searchLoaded('ا'), isEmpty);
    });

    test('respects the limit', () {
      expect(repo.searchLoaded('الله', limit: 5).length, 5);
    });
  });
}
