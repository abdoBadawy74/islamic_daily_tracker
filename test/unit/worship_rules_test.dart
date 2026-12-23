import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/statistics/domain/commitment_calculator.dart';
import 'package:islamic_daily_tracker/features/worship/domain/worship_rules.dart';

WorshipModel _w(
  String id, {
  String name = 'عبادة',
  WorshipType type = WorshipType.boolean_,
  String category = 'general',
  int? target,
  String? seedKey,
  DateTime? createdAt,
}) => WorshipModel(
  id: id,
  name: name,
  type: type,
  category: category,
  target: target,
  seedKey: seedKey,
  createdAt: createdAt ?? DateTime(2020, 1, 1),
);

DailyRecord _r(
  String worshipId,
  DateTime date, {
  bool done = true,
  int value = 1,
  int target = 1,
}) => DailyRecord(
  id: '$worshipId-$date',
  worshipId: worshipId,
  date: date,
  isCompleted: done,
  currentValue: value,
  targetValue: target,
);

DateTime _greg(int y, int m, int d) =>
    AppDateUtils.getDateOnly(HijriCalendar().hijriToGregorian(y, m, d));

void main() {
  group('CounterStep (#15)', () {
    test('a tap is always +/-1 so exact targets like 33 are reachable', () {
      var v = 0;
      for (var i = 0; i < 40; i++) {
        v = CounterStep.next(current: v, target: 33, delta: 1);
      }
      expect(v, 33);
      expect(CounterStep.next(current: 33, target: 33, delta: -1), 32);
    });

    test('long-press big step never jumps over the target', () {
      expect(CounterStep.bigStepFor(33), 10);
      expect(CounterStep.bigStepFor(12), isNull);
      expect(CounterStep.next(current: 30, target: 33, delta: 10), 33);
      expect(CounterStep.next(current: 33, target: 33, delta: 10), 33);
    });

    test(
      'decrement never goes below zero and is not clamped to a lowered target',
      () {
        expect(CounterStep.next(current: 0, target: 5, delta: -1), 0);
        expect(CounterStep.next(current: 25, target: 20, delta: -1), 24);
      },
    );
  });

  group('WorshipGoal (#21)', () {
    test('uses the CURRENT worship target, not the stale record target', () {
      final w = _w('c', type: WorshipType.counter, target: 20);
      final rec = _r(
        'c',
        DateTime(2026, 1, 1),
        done: true,
        value: 12,
        target: 12,
      );
      expect(rec.isGoalMet, isTrue); // record snapshot says done...
      expect(WorshipGoal.isMet(w, rec), isFalse); // ...but 12/20 is not met
      expect(WorshipGoal.isMet(w.copyWith(target: 10), rec), isTrue);
    });

    test('boolean worships use isCompleted', () {
      final w = _w('b');
      expect(WorshipGoal.isMet(w, _r('b', DateTime(2026, 1, 1))), isTrue);
      expect(
        WorshipGoal.isMet(
          w,
          _r('b', DateTime(2026, 1, 1), done: false, value: 0),
        ),
        isFalse,
      );
      expect(WorshipGoal.isMet(w, null), isFalse);
    });
  });

  group('WorshipInputRules (#14)', () {
    test('quantity validation', () {
      expect(WorshipInputRules.validateQuantity('٣', max: 1000).value, 3);
      expect(WorshipInputRules.validateQuantity('۱۲', max: 1000).value, 12);
      expect(
        WorshipInputRules.validateQuantity('', max: 1000).isValid,
        isFalse,
      );
      expect(
        WorshipInputRules.validateQuantity('-2', max: 1000).isValid,
        isFalse,
      );
      expect(
        WorshipInputRules.validateQuantity('1001', max: 1000).isValid,
        isFalse,
      );
      expect(
        WorshipInputRules.validateQuantity('abc', max: 1000).isValid,
        isFalse,
      );
      expect(WorshipInputRules.validateQuantity('0', max: 1000).value, 0);
    });

    test('target validation accepts Arabic digits and rejects 0', () {
      expect(WorshipInputRules.validateTarget('٣٣'), isNull);
      expect(WorshipInputRules.validateTarget('0'), isNotNull);
      expect(WorshipInputRules.validateTarget(''), isNotNull);
      expect(WorshipInputRules.validateTarget('999999'), isNotNull);
    });
  });

  group('WorshipSchedule (#22)', () {
    final monday = _w(
      'mon',
      name: 'صيام الاثنين',
      category: 'fasting',
      seedKey: 'fast_monday',
    );
    final whiteDays = _w(
      'wd',
      name: 'الأيام القمرية',
      category: 'fasting',
      seedKey: 'fast_white_days',
    );

    test('Monday fasting applies only on Mondays', () {
      expect(
        WorshipSchedule.ruleApplies(monday, DateTime(2026, 12, 21)),
        isTrue,
      ); // Mon
      expect(
        WorshipSchedule.ruleApplies(monday, DateTime(2026, 12, 22)),
        isFalse,
      );
    });

    test(
      'white days apply on 13-15 Hijri (not in Ramadan), honouring the offset',
      () {
        final d13 = _greg(1448, 7, 13);
        expect(WorshipSchedule.ruleApplies(whiteDays, d13), isTrue);
        expect(
          WorshipSchedule.ruleApplies(whiteDays, AppDateUtils.addDays(d13, -1)),
          isFalse,
        );
        // With +1 offset the day before is already the 13th.
        expect(
          WorshipSchedule.ruleApplies(
            whiteDays,
            AppDateUtils.addDays(d13, -1),
            hijriOffset: 1,
          ),
          isTrue,
        );
        expect(
          WorshipSchedule.ruleApplies(whiteDays, _greg(1448, 9, 13)),
          isFalse,
        );
      },
    );

    test('does not apply before created_at unless actually logged', () {
      final w = _w('x', createdAt: DateTime(2026, 6, 10, 15, 30));
      expect(WorshipSchedule.appliesOn(w, DateTime(2026, 6, 9)), isFalse);
      expect(WorshipSchedule.appliesOn(w, DateTime(2026, 6, 10)), isTrue);
      expect(
        WorshipSchedule.appliesOn(w, DateTime(2026, 6, 9), hasMetRecord: true),
        isTrue,
      );
    });
  });

  group('WorshipSchedule.visibilityHint', () {
    test('explains when a custom weekday fast shows up', () {
      expect(
        WorshipSchedule.visibilityHint(
          _w('m', name: 'الاثنين', category: 'fasting'),
        ),
        contains('يوم الاثنين'),
      );
      expect(
        WorshipSchedule.visibilityHint(
          _w('t', name: 'صيام الخميس', category: 'fasting'),
        ),
        contains('يوم الخميس'),
      );
    });

    test('is null for worships shown every day', () {
      for (final name in ['.', 'يوم']) {
        expect(
          WorshipSchedule.visibilityHint(
            _w(name, name: name, category: 'fasting'),
          ),
          isNull,
        );
      }
      expect(WorshipSchedule.visibilityHint(_w('g', name: 'الاثنين')), isNull);
    });
  });

  group('CommitmentCalculator (#4, #16, #22)', () {
    const calc = CommitmentCalculator();
    final days = AppDateUtils.daysInRange(
      DateTime(2026, 12, 15),
      DateTime(2026, 12, 21),
    ); // Tue..Mon

    test('Monday fasting fasted on its only Monday = 100%', () {
      final monday = _w(
        'mon',
        name: 'صيام الاثنين',
        category: 'fasting',
        seedKey: 'fast_monday',
      );
      final c = calc.forWorship(
        worship: monday,
        days: days,
        recordIndex: CommitmentCalculator.indexRecords([
          _r('mon', DateTime(2026, 12, 21)),
        ]),
      );
      expect(c.applicableDays, 1);
      expect(c.completedDays, 1);
      expect(c.percentage, 100);
    });

    test('no data means 0%, never a fabricated value', () {
      final w = _w('a');
      final c = calc.forWorship(worship: w, days: days, recordIndex: const {});
      expect(c.percentage, 0);
      expect(
        calc.periodPercentage(worships: [w], days: days, recordIndex: const {}),
        0,
      );
    });

    test('successful days ignore records of inactive/deleted worships', () {
      final a = _w('a');
      final b = _w('b');
      final day = DateTime(2026, 12, 20);
      final index = CommitmentCalculator.indexRecords([
        _r('a', day),
        _r('deleted', day),
        _r('deleted2', day),
      ]);
      // Active: a, b -> 1/2 = 50% < 70% even though 3 records exist.
      expect(
        calc.successfulDays(worships: [a, b], days: [day], recordIndex: index),
        0,
      );
      expect(
        calc.successfulDays(worships: [a], days: [day], recordIndex: index),
        1,
      );
    });

    test('period percentage counts prayers and only applicable worships', () {
      final a = _w('a');
      final monday = _w(
        'mon',
        name: 'صيام الاثنين',
        category: 'fasting',
        seedKey: 'fast_monday',
      );
      final day = DateTime(2026, 12, 22); // Tuesday: Monday fast not applicable
      final pct = calc.periodPercentage(
        worships: [a, monday],
        days: [day],
        recordIndex: CommitmentCalculator.indexRecords([_r('a', day)]),
        prayersDoneByDay: {AppDateUtils.dateToKey(day): 4},
      );
      // (1 worship + 4 prayers) / (1 applicable worship + 5 prayers)
      expect(pct, closeTo(5 / 6 * 100, 0.001));
    });
  });

  group('Fasting rules (task 7)', () {
    final monday = _w(
      'mon',
      name: 'صيام الاثنين',
      category: 'fasting',
      seedKey: 'fast_monday',
    );
    final whiteDays = _w(
      'wd',
      name: 'الأيام القمرية',
      category: 'fasting',
      seedKey: 'fast_white_days',
    );
    final special = _w(
      'sp',
      name: 'الأيام الخاصة (عاشوراء وغيرها)',
      category: 'fasting',
      seedKey: 'fast_special_days',
    );
    final qada = _w(
      'qada',
      name: 'قضاء رمضان',
      category: 'fasting',
      type: WorshipType.counter,
      target: 6,
    );

    test('a fasting counter is a days goal: one fast per day', () {
      expect(WorshipGoal.isFastingDaysGoal(qada), isTrue);
      expect(WorshipGoal.targetFor(qada), 1);
      expect(WorshipGoal.monthlyDaysGoal(qada), 6);
      final day = DateTime(2026, 12, 22);
      expect(WorshipGoal.isMet(qada, _r('qada', day, done: false)), isTrue);
      expect(
        WorshipGoal.isMet(qada, _r('qada', day, done: false, value: 0)),
        isFalse,
      );
      // Non-fasting counters keep their daily repetition target.
      final tasbih = _w('t', type: WorshipType.counter, target: 33);
      expect(WorshipGoal.isFastingDaysGoal(tasbih), isFalse);
      expect(WorshipGoal.targetFor(tasbih), 33);
    });

    test('a days goal only counts on days that were actually fasted', () {
      final day = DateTime(2026, 12, 22);
      expect(WorshipSchedule.appliesOn(qada, day), isFalse);
      expect(WorshipSchedule.appliesOn(qada, day, hasMetRecord: true), isTrue);
      expect(WorshipSchedule.visibleInFastingScreen(qada, day), isTrue);
    });

    test('fasting is never offered on Eid or the days of Tashreeq', () {
      final eidFitr = _greg(1448, 10, 1);
      final eidAdha = _greg(1448, 12, 10);
      final tashreeq13 = _greg(1448, 12, 13);
      for (final d in [eidFitr, eidAdha, tashreeq13]) {
        expect(WorshipSchedule.isForbiddenFastingDay(d), isTrue);
        for (final w in [monday, whiteDays, special, qada]) {
          expect(
            WorshipSchedule.visibleInFastingScreen(w, d, isSpecialFastingDay: (_) => true),
            isFalse,
            reason: '${w.name} on ${AppDateUtils.dateToKey(d)}',
          );
        }
      }
      // 13 Dhu al-Hijjah is a white day by number but forbidden.
      expect(WorshipSchedule.ruleApplies(whiteDays, tashreeq13), isFalse);
      expect(WorshipSchedule.isForbiddenFastingDay(_greg(1448, 12, 9)), isFalse);
      // Arafah is still offered.
      expect(
        WorshipSchedule.visibleInFastingScreen(special, _greg(1448, 12, 9)),
        isTrue,
      );
      // The six of Shawwal can be fasted after Eid.
      expect(
        WorshipSchedule.visibleInFastingScreen(special, _greg(1448, 10, 20)),
        isTrue,
      );
    });

    test('voluntary fasts are hidden during Ramadan, Ramadan fast is not', () {
      // Find a Monday inside Ramadan 1448.
      var d = _greg(1448, 9, 1);
      while (d.weekday != DateTime.monday) {
        d = AppDateUtils.addDays(d, 1);
      }
      expect(WorshipSchedule.ruleApplies(monday, d), isFalse);
      expect(WorshipSchedule.visibleInFastingScreen(monday, d), isFalse);
      final ramadan = _w(
        'rf',
        name: 'الصيام',
        category: 'fasting',
        seedKey: 'ramadan_fasting',
      );
      expect(WorshipSchedule.ruleApplies(ramadan, d), isTrue);
      expect(WorshipSchedule.visibleInFastingScreen(ramadan, d), isTrue);
    });

    test('monthly commitment of a days goal counts fasted days', () {
      const calc = CommitmentCalculator();
      final days = AppDateUtils.daysInRange(
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 21),
      );
      final c = calc.forWorship(
        worship: qada,
        days: days,
        recordIndex: CommitmentCalculator.indexRecords([
          _r('qada', DateTime(2026, 12, 16), done: false),
          _r('qada', DateTime(2026, 12, 18), done: true),
          // A legacy record that stored 3 "repetitions" is still one day.
          _r('qada', DateTime(2026, 12, 19), done: false, value: 3, target: 6),
        ]),
      );
      expect(c.completedDays, 3);
      expect(c.applicableDays, 3);
    });
  });
}
