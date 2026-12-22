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

  static int targetFor(WorshipModel w) {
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
    if (_isMonday(w)) return date.weekday == DateTime.monday;
    if (_isThursday(w)) return date.weekday == DateTime.thursday;
    if (_isWhiteDays(w)) {
      final h = AppDateUtils.hijriOf(date, offsetDays: hijriOffset);
      return h.hMonth != 9 && h.hDay >= 13 && h.hDay <= 15;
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
    if (!ruleApplies(
      w,
      date,
      hijriOffset: hijriOffset,
      isSpecialFastingDay: isSpecialFastingDay,
    )) {
      return false;
    }
    if (hasMetRecord) return true;
    return AppDateUtils.daysBetween(w.createdAt, date) >= 0;
  }

  /// Wider window used only to decide whether to SHOW a fasting item on the
  /// fasting screen (lets users log the white days around 13-15, etc.).
  static bool visibleInFastingScreen(
    WorshipModel w,
    DateTime date, {
    int hijriOffset = 0,
    bool Function(DateTime date)? isSpecialFastingDay,
  }) {
    if (_isMonday(w)) return date.weekday == DateTime.monday;
    if (_isThursday(w)) return date.weekday == DateTime.thursday;
    final h = AppDateUtils.hijriOf(date, offsetDays: hijriOffset);
    if (_isWhiteDays(w)) return h.hMonth != 9 && h.hDay >= 11 && h.hDay <= 16;
    if (_isSpecialDays(w)) {
      if (isSpecialFastingDay?.call(date) ?? false) return true;
      if (h.hMonth == 1 && h.hDay >= 7 && h.hDay <= 12) return true;
      if (h.hMonth == 12 && h.hDay >= 1 && h.hDay <= 10) return true;
      if (h.hMonth == 10 && h.hDay >= 1 && h.hDay <= 10) return true;
      return false;
    }
    return true;
  }
}
