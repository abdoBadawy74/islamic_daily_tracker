import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/core/utils/digit_utils.dart';

void main() {
  group('DigitUtils', () {
    test('normalizes Arabic-Indic and Persian digits', () {
      expect(DigitUtils.normalize('٣٣'), '33');
      expect(DigitUtils.normalize('۱۲۰'), '120');
      expect(DigitUtils.normalize(' 4٥ '), '45');
    });

    test('tryParseInt', () {
      expect(DigitUtils.tryParseInt('٣'), 3);
      expect(DigitUtils.tryParseInt('۹۹'), 99);
      expect(DigitUtils.tryParseInt(''), isNull);
      expect(DigitUtils.tryParseInt('abc'), isNull);
      expect(DigitUtils.tryParseInt('١٫٥'), isNull); // decimals rejected
      expect(DigitUtils.tryParseInt('−٢'), -2);
    });
  });

  group('AppDateUtils calendar arithmetic (DST-safe)', () {
    test('addDays crosses month / year / leap boundaries', () {
      expect(
        AppDateUtils.addDays(DateTime(2026, 12, 31), 1),
        DateTime(2027, 1, 1),
      );
      expect(
        AppDateUtils.addDays(DateTime(2028, 3, 1), -1),
        DateTime(2028, 2, 29),
      );
      expect(
        AppDateUtils.addDays(DateTime(2026, 1, 1), -1),
        DateTime(2025, 12, 31),
      );
    });

    test('addDays yields consecutive calendar days around DST', () {
      // Egypt (last Fri of April / Oct), EU (last Sun of March / Oct) and US
      // DST switch dates. Run with e.g. TZ=Africa/Cairo to exercise real DST.
      for (final start in [
        DateTime(2026, 4, 20),
        DateTime(2026, 10, 25),
        DateTime(2026, 3, 25),
        DateTime(2026, 3, 5),
        DateTime(2026, 10, 28),
      ]) {
        var d = start;
        for (var i = 0; i < 14; i++) {
          final next = AppDateUtils.addDays(d, 1);
          // (hour may be 1 where local midnight does not exist, e.g. Cairo)
          expect(next.hour, lessThanOrEqualTo(1));
          expect(AppDateUtils.daysBetween(d, next), 1);
          expect(
            AppDateUtils.dateToKey(next),
            isNot(AppDateUtils.dateToKey(d)),
          );
          d = next;
        }
        expect(AppDateUtils.daysBetween(start, d), 14);
      }
    });

    test('daysInRange is inclusive with no duplicates or gaps', () {
      final days = AppDateUtils.daysInRange(
        DateTime(2026, 3, 20),
        DateTime(2026, 4, 30),
      );
      expect(days.length, 42);
      expect(days.map(AppDateUtils.dateToKey).toSet().length, 42);
      expect(
        AppDateUtils.daysInRange(DateTime(2026, 5, 2), DateTime(2026, 5, 1)),
        isEmpty,
      );
    });

    test('isFuture compares calendar days only', () {
      final now = DateTime(2026, 12, 22, 23, 59);
      expect(AppDateUtils.isFuture(DateTime(2026, 12, 22), now: now), isFalse);
      expect(AppDateUtils.isFuture(DateTime(2026, 12, 23), now: now), isTrue);
      expect(AppDateUtils.isFuture(DateTime(2026, 12, 21), now: now), isFalse);
    });

    test('hijriOf applies the user offset', () {
      final d = DateTime(2026, 12, 22);
      final base = AppDateUtils.hijriOf(d);
      final plusOne = AppDateUtils.hijriOf(d, offsetDays: 1);
      final expected = AppDateUtils.hijriOf(AppDateUtils.addDays(d, 1));
      expect(plusOne.hDay, expected.hDay);
      expect(plusOne.hMonth, expected.hMonth);
      expect(
        AppDateUtils.formatHijriDate(d, offsetDays: 0),
        contains('${base.hDay} '),
      );
    });
  });
}
