import 'package:intl/intl.dart';
import 'package:hijri/hijri_calendar.dart';

class AppDateUtils {
  AppDateUtils._();

  static const List<String> arabicDayNames = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static const List<String> hijriMonthNames = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الثاني',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static String getDayName(DateTime date) {
    return arabicDayNames[date.weekday - 1];
  }

  static String formatGregorianDate(DateTime date) {
    final months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  /// Hijri date of [date], shifted by the user's moon-sighting adjustment
  /// ([offsetDays], -2..2, from AppSettings.hijriAdjustment).
  static HijriCalendar hijriOf(DateTime date, {int offsetDays = 0}) {
    return HijriCalendar.fromDate(addDays(getDateOnly(date), offsetDays));
  }

  static String hijriMonthName(HijriCalendar hijri) {
    return (hijri.hMonth >= 1 && hijri.hMonth <= 12)
        ? hijriMonthNames[hijri.hMonth - 1]
        : hijri.longMonthName;
  }

  static String formatHijriDate(DateTime date, {int offsetDays = 0}) {
    final hijri = hijriOf(date, offsetDays: offsetDays);
    final monthName = (hijri.hMonth >= 1 && hijri.hMonth <= 12)
        ? hijriMonthNames[hijri.hMonth - 1]
        : hijri.longMonthName;
    return '${hijri.hDay} $monthName ${hijri.hYear} هـ';
  }

  static bool isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static DateTime getDateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  /// Calendar-day arithmetic that is safe across DST changes
  /// (unlike `date.add(Duration(days: n))` on a local midnight).
  static DateTime addDays(DateTime date, int days) {
    return DateTime(date.year, date.month, date.day + days);
  }

  /// Whole calendar days from [from] to [to] (negative if [to] is earlier).
  static int daysBetween(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  /// Every calendar day from [start] to [end] inclusive (date-only values).
  static List<DateTime> daysInRange(DateTime start, DateTime end) {
    final n = daysBetween(start, end);
    if (n < 0) return const [];
    return [for (var i = 0; i <= n; i++) addDays(start, i)];
  }

  /// True if [date] is after today's calendar date (relative to [now]).
  static bool isFuture(DateTime date, {DateTime? now}) {
    return daysBetween(now ?? DateTime.now(), date) > 0;
  }

  static String dateToKey(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }
}
