import 'dart:math' as math;

import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/core/utils/digit_utils.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';

/// Pure business rules for worships (no Flutter / DB dependencies).

/// Goal rules: always evaluated against the worship's CURRENT target/type, so
/// editing a worship never leaves a stale "done" state (#21).
class WorshipGoal {
  WorshipGoal._();

  /// A non-boolean worship in the fasting category is a *days goal*: one
  /// can fast at most once per day, so each day is fasted (1) or not (0) and
  /// [WorshipModel.target] is the number of days aimed for in the Hijri
  /// month (e.g. qada days, the six of Shawwal). Treating it as a daily
  /// repetition counter produced "0 / 100" per day and "x / 3000" per month.
  static bool isFastingDaysGoal(WorshipModel w) =>
      w.category == 'fasting' && w.type != WorshipType.boolean_;

  /// Days aimed for in the Hijri month for a fasting days goal.
  static int monthlyDaysGoal(WorshipModel w) => _positive(w.target) ?? 1;

  static int targetFor(WorshipModel w) {
    if (isFastingDaysGoal(w)) return 1;
    switch (w.type) {
      case WorshipType.boolean_:
        return 1;
      case WorshipType.counter:
        return _positive(w.target) ?? 100;
      case WorshipType.quantity:
        return _positive(w.target) ?? 20;
      case WorshipType.duration:
        return _positive(w.target) ?? 30;
    }
  }

  static int? _positive(int? v) => (v != null && v > 0) ? v : null;

  static bool isMet(WorshipModel w, DailyRecord? record) {
    if (record == null) return false;
    if (w.type == WorshipType.boolean_) return record.isCompleted;
    if (isFastingDaysGoal(w)) {
      return record.isCompleted || record.currentValue >= 1;
    }
    return record.currentValue >= targetFor(w);
  }

  /// Upper bound accepted for a quantity/duration entry.
  static int maxEntryFor(WorshipModel w) => math.max(1000, targetFor(w) * 10);
}

/// Result of validating a typed quantity.
class QuantityValidation {
  final int? value;
  final String? error;

  const QuantityValidation._(this.value, this.error);
  const QuantityValidation.ok(int v) : this._(v, null);
  const QuantityValidation.fail(String e) : this._(null, e);

  bool get isValid => error == null;
}

class WorshipInputRules {
  WorshipInputRules._();

  /// Validates a quantity/duration typed by the user (Arabic-Indic and
  /// Persian digits accepted). Empty input is an error, never a silent 0.
  static QuantityValidation validateQuantity(String raw, {required int max}) {
    final normalized = DigitUtils.normalize(raw);
    if (normalized.isEmpty) {
      return const QuantityValidation.fail('يرجى إدخال رقم');
    }
    final n = int.tryParse(normalized);
    if (n == null) {
      return const QuantityValidation.fail('يرجى إدخال رقم صحيح');
    }
    if (n < 0) {
      return const QuantityValidation.fail('لا يمكن أن تكون القيمة سالبة');
    }
    if (n > max) {
      return QuantityValidation.fail('القيمة كبيرة جداً (الحد الأقصى $max)');
    }
    return QuantityValidation.ok(n);
  }

  static const int maxTarget = 10000;

  /// Validates a daily target in the add/edit dialog. Returns an error or null.
  static String? validateTarget(String? raw) {
    if (raw == null || DigitUtils.normalize(raw).isEmpty) {
      return 'يرجى تحديد الهدف اليومي';
    }
    final n = DigitUtils.tryParseInt(raw);
    if (n == null || n <= 0) return 'يرجى إدخال رقم صحيح أكبر من الصفر';
    if (n > maxTarget) return 'الهدف كبير جداً (الحد الأقصى $maxTarget)';
    return null;
  }
}

/// Counter stepping (#15): one tap = +/-1; a long-press adds a bigger step
/// for large targets, but never jumps over the target.
class CounterStep {
  CounterStep._();

  static const int bigStepSize = 10;

  /// Big step for long-press on "+", or null if the target is small.
  static int? bigStepFor(int target) => target > 12 ? bigStepSize : null;

  static int next({
    required int current,
    required int target,
    required int delta,
  }) {
    if (delta > 0) {
      if (current >= target) return current;
      return math.min(current + delta, target);
    }
    return math.max(0, current + delta);
  }
}

/// Which days a worship applies to (#22): Monday/Thursday fasting only on
/// those weekdays, the white days only on 13-15 Hijri, etc.
class WorshipSchedule {
  WorshipSchedule._();

  static bool _isFasting(WorshipModel w) => w.category == 'fasting';

  static bool _isMonday(WorshipModel w) =>
      w.seedKey == 'fast_monday' ||
      (_isFasting(w) && w.name.contains('الاثنين'));
  static bool _isThursday(WorshipModel w) =>
      w.seedKey == 'fast_thursday' ||
      (_isFasting(w) && w.name.contains('الخميس'));
  static bool _isWhiteDays(WorshipModel w) =>
      w.seedKey == 'fast_white_days' ||
      (_isFasting(w) && w.name.contains('القمرية'));
  static bool _isSpecialDays(WorshipModel w) =>
      w.seedKey == 'fast_special_days' ||
      (_isFasting(w) && w.name.contains('الخاصة'));

  /// Arabic note on when a fast is shown, or null if it shows every day.
  static String? visibilityHint(WorshipModel w) {
    if (_isMonday(w)) return 'تظهر في صفحة الصيام يوم الاثنين فقط';
    if (_isThursday(w)) return 'تظهر في صفحة الصيام يوم الخميس فقط';
    if (_isWhiteDays(w)) {
      return 'تظهر في صفحة الصيام أيام ١٣ و١٤ و١٥ من الشهر الهجري';
    }
    if (_isSpecialDays(w)) {
      return 'تظهر في صفحة الصيام في المواسم الخاصة مثل عاشوراء وعرفة';
    }
    return null;
  }

  /// Voluntary fasts that are superseded by the obligatory fast in Ramadan.
  static bool _isSunnahFast(WorshipModel w) =>
      _isMonday(w) || _isThursday(w) || _isWhiteDays(w) || _isSpecialDays(w);

  /// Days on which fasting is forbidden: Eid al-Fitr (1 Shawwal), Eid
  /// al-Adha (10 Dhu al-Hijjah) and the days of Tashreeq (11-13).
  static bool isForbiddenFastingDay(DateTime date, {int hijriOffset = 0}) {
    final h = AppDateUtils.hijriOf(date, offsetDays: hijriOffset);
    return forbiddenReason(h.hMonth, h.hDay) != null;
  }

  /// Arabic reason when ([hMonth], [hDay]) is a forbidden fasting day.
  static String? forbiddenReason(int hMonth, int hDay) {
    if (hMonth == 10 && hDay == 1) return 'يوم عيد الفطر';
    if (hMonth == 12 && hDay == 10) return 'يوم عيد الأضحى';
    if (hMonth == 12 && hDay >= 11 && hDay <= 13) return 'أيام التشريق';
    return null;
  }

  /// Strict applicability by rule only (ignores created_at).
  ///
  /// [isSpecialFastingDay] decides special occasions (Ashura, Arafah, ...);
  /// it receives the Gregorian date and must apply [hijriOffset] itself.
  static bool ruleApplies(
    WorshipModel w,
    DateTime date, {
    int hijriOffset = 0,
    bool Function(DateTime date)? isSpecialFastingDay,
  }) {
    if (_isFasting(w)) {
      final h = AppDateUtils.hijriOf(date, offsetDays: hijriOffset);
      if (forbiddenReason(h.hMonth, h.hDay) != null) return false;
      // In Ramadan the obligatory fast replaces the voluntary ones.
      if (h.hMonth == 9 && _isSunnahFast(w)) return false;
      // A days goal is optional on any single day: it only counts when the
      // day was actually fasted (see appliesOn).
      if (WorshipGoal.isFastingDaysGoal(w)) return false;
    }
    if (_isMonday(w)) return date.weekday == DateTime.monday;
    if (_isThursday(w)) return date.weekday == DateTime.thursday;
    if (_isWhiteDays(w)) {
      final h = AppDateUtils.hijriOf(date, offsetDays: hijriOffset);
      return h.hDay >= 13 && h.hDay <= 15;
    }
    if (_isSpecialDays(w)) {
      return isSpecialFastingDay?.call(date) ?? false;
    }
    return true;
  }

  /// Applicability for statistics: the rule applies and the worship existed
  /// (created_at onward), or the user actually logged it that day.
  static bool appliesOn(
    WorshipModel w,
    DateTime date, {
    int hijriOffset = 0,
    bool Function(DateTime date)? isSpecialFastingDay,
    bool hasMetRecord = false,
  }) {
    if (WorshipGoal.isFastingDaysGoal(w)) return hasMetRecord;
    if (!ruleApplies(
      w,
      date,
      hijriOffset: hijriOffset,
      isSpecialFastingDay: isSpecialFastingDay,
    )) {
      return hasMetRecord &&
          _isSpecialDays(w) &&
          visibleInFastingScreen(
            w,
            date,
            hijriOffset: hijriOffset,
            isSpecialFastingDay: isSpecialFastingDay,
          );
    }
    if (hasMetRecord) return true;
    return AppDateUtils.daysBetween(w.createdAt, date) >= 0;
  }

  /// Whether to SHOW a fasting item on the fasting screen. Special fasts get
  /// a wider window than their rule (e.g. the six of Shawwal on any day after
  /// Eid); a day logged in it still counts, see [appliesOn].
  static bool visibleInFastingScreen(
    WorshipModel w,
    DateTime date, {
    int hijriOffset = 0,
    bool Function(DateTime date)? isSpecialFastingDay,
  }) {
    final h = AppDateUtils.hijriOf(date, offsetDays: hijriOffset);
    if (_isFasting(w)) {
      if (forbiddenReason(h.hMonth, h.hDay) != null) return false;
      if (h.hMonth == 9 && _isSunnahFast(w)) return false;
    }
    if (_isMonday(w)) return date.weekday == DateTime.monday;
    if (_isThursday(w)) return date.weekday == DateTime.thursday;
    if (_isWhiteDays(w)) return h.hDay >= 13 && h.hDay <= 15;
    if (_isSpecialDays(w)) {
      if (isSpecialFastingDay?.call(date) ?? false) return true;
      // Tasu'a/Ashura and the day around them.
      if (h.hMonth == 1 && h.hDay >= 7 && h.hDay <= 12) return true;
      // The first nine days of Dhu al-Hijjah (incl. Arafah).
      if (h.hMonth == 12 && h.hDay <= 9) return true;
      // The six days of Shawwal can be fasted on any day after Eid.
      if (h.hMonth == 10) return true;
      return false;
    }
    return true;
  }
}
