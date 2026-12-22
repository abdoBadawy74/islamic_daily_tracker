import 'package:adhan/adhan.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';

class CityLocation {
  final String name;
  final double latitude;
  final double longitude;

  const CityLocation(this.name, this.latitude, this.longitude);
}

class PrayerTimeService {
  PrayerTimeService._();

  static const List<CityLocation> presetCities = [
    CityLocation('القاهرة، مصر', 30.0444, 31.2357),
    CityLocation('الإسكندرية، مصر', 31.2001, 29.9187),
    CityLocation('مكة المكرمة، السعودية', 21.3891, 39.8579),
    CityLocation('المدينة المنورة، السعودية', 24.5247, 39.5692),
    CityLocation('الرياض، السعودية', 24.7136, 46.6753),
    CityLocation('جدة، السعودية', 21.4858, 39.1925),
    CityLocation('دبي، الإمارات', 25.2048, 55.2708),
    CityLocation('الدوحة، قطر', 25.2854, 51.5310),
    CityLocation('الكويت', 29.3759, 47.9774),
    CityLocation('عمّان، الأردن', 31.9454, 35.9284),
    CityLocation('بغداد، العراق', 33.3152, 44.3661),
    CityLocation('القدس، فلسطين', 31.7683, 35.2137),
    CityLocation('تونس', 36.8065, 10.1815),
    CityLocation('الجزائر', 36.7538, 3.0588),
    CityLocation('الرباط، المغرب', 34.0209, -6.8416),
  ];

  /// Calculation methods offered in settings: key → Arabic label.
  /// Keys are persisted in [AppSettings.calculationMethod].
  static const Map<String, String> calculationMethodLabels = {
    'egyptian': 'الهيئة المصرية العامة للمساحة',
    'ummAlQura': 'أم القرى (مكة المكرمة)',
    'muslimWorldLeague': 'رابطة العالم الإسلامي',
    'karachi': 'جامعة العلوم الإسلامية بكراتشي',
    'dubai': 'دبي (الخليج)',
    'kuwait': 'الكويت',
    'qatar': 'قطر',
    'singapore': 'سنغافورة',
    'turkey': 'رئاسة الشؤون الدينية التركية',
    'northAmerica': 'أمريكا الشمالية (ISNA)',
    'moonsightingCommittee': 'لجنة رؤية الهلال',
  };

  static const Map<String, String> madhabLabels = {
    'shafi': 'الجمهور (شافعي، مالكي، حنبلي)',
    'hanafi': 'الحنفي',
  };

  /// Maps a persisted method key to the adhan package enum. Unknown → egyptian.
  static CalculationMethod calculationMethodFromKey(String key) {
    switch (key) {
      case 'ummAlQura':
        return CalculationMethod.umm_al_qura;
      case 'muslimWorldLeague':
        return CalculationMethod.muslim_world_league;
      case 'karachi':
        return CalculationMethod.karachi;
      case 'northAmerica':
        return CalculationMethod.north_america;
      case 'dubai':
        return CalculationMethod.dubai;
      case 'kuwait':
        return CalculationMethod.kuwait;
      case 'qatar':
        return CalculationMethod.qatar;
      case 'singapore':
        return CalculationMethod.singapore;
      case 'turkey':
        return CalculationMethod.turkey;
      case 'moonsightingCommittee':
        return CalculationMethod.moon_sighting_committee;
      case 'egyptian':
      default:
        return CalculationMethod.egyptian;
    }
  }

  static Madhab madhabFromKey(String key) =>
      key == 'hanafi' ? Madhab.hanafi : Madhab.shafi;

  /// Sensible default calculation method for a preset city (user can override).
  static String defaultMethodForCity(String cityName) {
    if (cityName.contains('السعودية')) return 'ummAlQura';
    if (cityName.contains('الإمارات')) return 'dubai';
    if (cityName.contains('قطر')) return 'qatar';
    if (cityName.startsWith('الكويت')) return 'kuwait';
    if (cityName.contains('مصر')) return 'egyptian';
    return 'muslimWorldLeague';
  }

  /// Builds adhan [CalculationParameters] for [date].
  ///
  /// Umm al-Qura: the adhan package does not apply the official Ramadan rule
  /// (Isha = Maghrib + 120 min instead of 90), so it is applied here when
  /// [date] falls in Hijri month 9 (after [hijriAdjustment] days).
  static CalculationParameters buildParameters({
    required DateTime date,
    String calculationMethod = 'egyptian',
    String madhab = 'shafi',
    int hijriAdjustment = 0,
  }) {
    final method = calculationMethodFromKey(calculationMethod);
    final params = method.getParameters();
    params.madhab = madhabFromKey(madhab);
    if (method == CalculationMethod.umm_al_qura) {
      final hijri = HijriCalendar.fromDate(
        DateTime(date.year, date.month, date.day + hijriAdjustment),
      );
      if (hijri.hMonth == 9) params.ishaInterval = 120;
    }
    return params;
  }

  /// Prayer times for [date] (default today). Pass the user's settings values
  /// for [calculationMethod], [madhab] and [hijriAdjustment]; use
  /// [getPrayerTimesForSettings] when an [AppSettings] is at hand.
  static Map<String, DateTime> getPrayerTimes(
    double latitude,
    double longitude, {
    DateTime? date,
    String calculationMethod = 'egyptian',
    String madhab = 'shafi',
    int hijriAdjustment = 0,
  }) {
    final targetDate = date ?? DateTime.now();
    final coordinates = Coordinates(latitude, longitude);
    final params = buildParameters(
      date: targetDate,
      calculationMethod: calculationMethod,
      madhab: madhab,
      hijriAdjustment: hijriAdjustment,
    );

    final prayerTimes = PrayerTimes(
      coordinates,
      DateComponents.from(targetDate),
      params,
    );

    return {
      'الفجر': prayerTimes.fajr,
      'الظهر': prayerTimes.dhuhr,
      'العصر': prayerTimes.asr,
      'المغرب': prayerTimes.maghrib,
      'العشاء': prayerTimes.isha,
    };
  }

  /// Prayer times using the location, method and madhab saved in [settings].
  static Map<String, DateTime> getPrayerTimesForSettings(
    AppSettings settings, {
    DateTime? date,
  }) {
    return getPrayerTimes(
      settings.latitude,
      settings.longitude,
      date: date,
      calculationMethod: settings.calculationMethod,
      madhab: settings.madhab,
      hijriAdjustment: settings.hijriAdjustment,
    );
  }

  static double getQiblaDirection(double latitude, double longitude) {
    return Qibla(Coordinates(latitude, longitude)).direction;
  }

  static String formatArabic12h(DateTime dt) {
    final h = dt.hour;
    final m = dt.minute.toString().padLeft(2, '0');
    final isPm = h >= 12;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m ${isPm ? 'م' : 'ص'}';
  }

  /// Detects current GPS coordinates if location services & permission are granted.
  static Future<({double lat, double lng, String name})?> detectLocation({
    bool requestPermissionIfNeeded = false,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        if (!requestPermissionIfNeeded) return null;
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );

      String placeName = 'الموقع الحالي';
      try {
        final geocoding = Geocoding(locale: const Locale('ar'));
        final placemarks = await geocoding
            .placemarkFromCoordinates(pos.latitude, pos.longitude)
            .timeout(const Duration(seconds: 5));

        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          final parts = <String>[];
          for (final candidate in [
            p.street,
            p.subLocality,
            p.locality,
            p.administrativeArea,
          ]) {
            final clean = candidate?.trim() ?? '';
            if (clean.isNotEmpty &&
                !clean.contains('+') &&
                !parts.contains(clean)) {
              parts.add(clean);
            }
            if (parts.length >= 3) break;
          }
          if (parts.isNotEmpty) {
            placeName = parts.join('، ');
          }
        }
      } catch (_) {}

      return (
        lat: pos.latitude,
        lng: pos.longitude,
        name: placeName,
      );
    } catch (_) {
      return null;
    }
  }
}
