import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/features/quran/data/quran_repository.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/services/quran_library_bootstrap.dart';

void main() {
  group('QuranLibraryBootstrap ayah numbering', () {
    test('known unique numbers', () {
      expect(QuranLibraryBootstrap.totalAyahs, 6236);
      expect(QuranLibraryBootstrap.ayahUniqueNumber(1, 1), 1);
      expect(QuranLibraryBootstrap.ayahUniqueNumber(1, 7), 7);
      expect(QuranLibraryBootstrap.ayahUniqueNumber(2, 1), 8);
      expect(QuranLibraryBootstrap.ayahUniqueNumber(2, 255), 262);
      expect(QuranLibraryBootstrap.ayahUniqueNumber(112, 1), 6222);
      expect(QuranLibraryBootstrap.ayahUniqueNumber(114, 6), 6236);
    });

    test('out-of-range input is clamped', () {
      expect(QuranLibraryBootstrap.ayahUniqueNumber(1, 0), 1);
      expect(QuranLibraryBootstrap.ayahUniqueNumber(1, 99), 7);
      expect(QuranLibraryBootstrap.ayahUniqueNumber(200, 1), 6231);
      expect(QuranLibraryBootstrap.surahAyahFromUnique(0), (surah: 1, ayah: 1));
      expect(QuranLibraryBootstrap.surahAyahFromUnique(99999), (
        surah: 114,
        ayah: 6,
      ));
    });

    test('surahAyahFromUnique is the inverse for every ayah', () {
      for (final s in QuranData.surahs) {
        for (var a = 1; a <= s.ayahCount; a++) {
          final uq = QuranLibraryBootstrap.ayahUniqueNumber(s.number, a);
          expect(QuranLibraryBootstrap.surahAyahFromUnique(uq), (
            surah: s.number,
            ayah: a,
          ));
        }
      }
    });

    test('matches the global ayah number of our bundled text', () async {
      final repo = QuranTextRepository.forTesting()
        ..loadFromJsonString(
          File('assets/data/quran_uthmani.json').readAsStringSync(),
        );
      for (final s in QuranData.surahs) {
        final surah = await repo.getSurah(s.number);
        expect(surah.ayahs.length, s.ayahCount);
        for (final a in surah.ayahs) {
          expect(
            a.number,
            QuranLibraryBootstrap.ayahUniqueNumber(s.number, a.numberInSurah),
          );
        }
      }
    });

    test('library lookups are inert before init', () {
      expect(QuranLibraryBootstrap.isReady, isFalse);
      expect(QuranLibraryBootstrap.pageOfAyah(112, 1), isNull);
      expect(QuranLibraryBootstrap.ayahsOnPage(604), isEmpty);
      // Must not throw.
      QuranLibraryBootstrap.setHighlights(const [1], page: 1);
      QuranLibraryBootstrap.clearSelection();
      QuranLibraryBootstrap.pauseLibraryAudio();
    });
  });
}
