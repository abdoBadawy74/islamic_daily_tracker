import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/daily_record.dart';
import 'package:islamic_daily_tracker/features/statistics/presentation/screens/calendar_history_screen.dart';

import '../../quran_actions_test.dart' show FakeQuranRepository;
import '../home/home_test_fakes.dart';

void main() {
  testWidgets('a day before the worships were added has a fixed total', (
    tester,
  ) async {
    final today = AppDateUtils.getDateOnly(DateTime.now());
    final yesterday = AppDateUtils.addDays(today, -1);
    final repo = FakeWorshipRepository(
      [
        for (final id in ['a', 'b', 'c'])
          worship(id, 'عبادة $id', category: 'general', createdAt: today),
      ],
      seed: [
        DailyRecord(
          id: 'r',
          worshipId: 'a',
          date: yesterday,
          isCompleted: true,
          currentValue: 1,
          targetValue: 1,
        ),
      ],
    );
    await tester.pumpWidget(
      wrapApp(const CalendarHistoryScreen(), [
        ...homeOverrides(worships: repo, selectedDate: today),
        quranRepositoryProvider.overrideWithValue(FakeQuranRepository()),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('history-prev')));
    await tester.pumpAndSettle();
    expect(find.text('أنجزت 1 من 3'), findsOneWidget);
  });
}
