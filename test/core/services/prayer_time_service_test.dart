import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';

void main() {
  group('calculation method mapping', () {
    test('every offered key maps to its adhan enum', () {
      const expected = {
        'egyptian': CalculationMethod.egyptian,
        'ummAlQura': CalculationMethod.umm_al_qura,
        'muslimWorldLeague': CalculationMethod.muslim_world_league,
        'karachi': CalculationMethod.karachi,
        'northAmerica': CalculationMethod.north_america,
        'dubai': CalculationMethod.dubai,
        'kuwait': CalculationMethod.kuwait,
        'qatar': CalculationMethod.qatar,
        'singapore': CalculationMethod.singapore,
        'turkey': CalculationMethod.turkey,
        'moonsightingCommittee': CalculationMethod.moon_sighting_committee,
      };
      expect(PrayerTimeService.calculationMethodLabels.keys.toSet(),
          expected.keys.toSet());
      expected.forEach((key, method) {
        expect(PrayerTimeService.calculationMethodFromKey(key), method,
            reason: key);
      });
    });

    test('unknown key falls back to egyptian', () {
      expect(PrayerTimeService.calculationMethodFromKey('bogus'),
          CalculationMethod.egyptian);
    });

    test('madhab mapping', () {
      expect(PrayerTimeService.madhabFromKey('hanafi'), Madhab.hanafi);
      expect(PrayerTimeService.madhabFromKey('shafi'), Madhab.shafi);
      expect(PrayerTimeService.madhabFromKey(''), Madhab.shafi);
    });

    test('preset city defaults', () {
      expect(PrayerTimeService.defaultMethodForCity('مكة المكرمة، السعودية'),
          'ummAlQura');
      expect(PrayerTimeService.defaultMethodForCity('الرياض، السعودية'),
          'ummAlQura');
      expect(PrayerTimeService.defaultMethodForCity('القاهرة، مصر'), 'egyptian');
      expect(PrayerTimeService.defaultMethodForCity('دبي، الإمارات'), 'dubai');
      expect(PrayerTimeService.defaultMethodForCity('الدوحة، قطر'), 'qatar');
      expect(PrayerTimeService.defaultMethodForCity('الكويت'), 'kuwait');
      expect(PrayerTimeService.defaultMethodForCity('تونس'), 'muslimWorldLeague');
      for (final city in PrayerTimeService.presetCities) {
        expect(
          PrayerTimeService.calculationMethodLabels
              .containsKey(PrayerTimeService.defaultMethodForCity(city.name)),
          isTrue,
          reason: city.name,
        );
      }
    });
  });

  group('prayer times', () {
    final date = DateTime(2026, 6, 15);
    const lat = 21.3891, lng = 39.8579; // Makkah

    test('method changes Fajr', () {
      final egy = PrayerTimeService.getPrayerTimes(lat, lng,
          date: date, calculationMethod: 'egyptian');
      final uaq = PrayerTimeService.getPrayerTimes(lat, lng,
          date: date, calculationMethod: 'ummAlQura');
      expect(egy['الفجر'], isNot(uaq['الفجر']));
    });

    test('hanafi Asr is later than shafi Asr', () {
      final shafi = PrayerTimeService.getPrayerTimes(lat, lng,
          date: date, madhab: 'shafi');
      final hanafi = PrayerTimeService.getPrayerTimes(lat, lng,
          date: date, madhab: 'hanafi');
      expect(hanafi['العصر']!.isAfter(shafi['العصر']!), isTrue);
      expect(hanafi['الظهر'], shafi['الظهر']);
    });

    test('Umm al-Qura Isha is Maghrib+90 normally and +120 in Ramadan', () {
      final outside = PrayerTimeService.getPrayerTimes(lat, lng,
          date: date, calculationMethod: 'ummAlQura');
      expect(outside['العشاء']!.difference(outside['المغرب']!).inMinutes,
          inInclusiveRange(89, 91));

      // Find a Ramadan day in 2027.
      var d = DateTime(2027, 1, 1);
      while (HijriCalendar.fromDate(d).hMonth != 9) {
        d = DateTime(d.year, d.month, d.day + 1);
      }
      d = DateTime(d.year, d.month, d.day + 5);
      final ramadan = PrayerTimeService.getPrayerTimes(lat, lng,
          date: d, calculationMethod: 'ummAlQura');
      expect(ramadan['العشاء']!.difference(ramadan['المغرب']!).inMinutes,
          inInclusiveRange(119, 121));
    });

    test('getPrayerTimesForSettings uses saved method and madhab', () {
      const s = AppSettings(
        latitude: lat,
        longitude: lng,
        calculationMethod: 'ummAlQura',
        madhab: 'hanafi',
      );
      final viaSettings =
          PrayerTimeService.getPrayerTimesForSettings(s, date: date);
      final direct = PrayerTimeService.getPrayerTimes(lat, lng,
          date: date, calculationMethod: 'ummAlQura', madhab: 'hanafi');
      expect(viaSettings, direct);
    });
  });
}
