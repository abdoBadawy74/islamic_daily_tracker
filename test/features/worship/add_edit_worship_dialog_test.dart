import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/widgets/add_edit_worship_dialog.dart';

import '../home/home_test_fakes.dart';

void main() {
  Future<FakeWorshipRepository> pumpDialog(
    WidgetTester tester, {
    String? category,
    WorshipModel? edit,
  }) async {
    final repo = FakeWorshipRepository([?edit]);
    await tester.pumpWidget(
      wrapApp(
        Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => AddEditWorshipDialog(
                    initialCategory: category,
                    worshipToEdit: edit,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        homeOverrides(worships: repo, selectedDate: DateTime(2026, 12, 21)),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('fasting offers a yes/no day or a monthly days goal', (
    tester,
  ) async {
    final repo = await pumpDialog(tester, category: 'fasting');

    await tester.tap(find.byKey(const ValueKey('worship-form-type-true')));
    await tester.pumpAndSettle();
    expect(find.text('صمت اليوم أم لا'), findsWidgets);
    expect(find.text('هدف عدد أيام في الشهر'), findsWidgets);
    expect(find.text(WorshipModel.worshipTypeToArabic(WorshipType.quantity)), findsNothing);
    await tester.tap(find.text('هدف عدد أيام في الشهر').last);
    await tester.pumpAndSettle();

    expect(find.text('عدد أيام الصيام المستهدفة في الشهر *'), findsOneWidget);
    final target = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('worship-form-target')),
        matching: find.byType(TextField),
      ),
    );
    expect(target.controller!.text, '3');

    await tester.enterText(find.byKey(const ValueKey('worship-form-name')), 'قضاء رمضان');
    await tester.enterText(find.byKey(const ValueKey('worship-form-target')), '٦');
    await tester.tap(find.text('إضافة').last);
    await tester.pumpAndSettle();

    final added = repo.worships.single;
    expect(added.category, 'fasting');
    expect(added.type, WorshipType.counter);
    expect(added.target, 6);
    expect(added.iconName, 'fasting');
  });

  testWidgets('other categories keep all tracking types and a category icon', (
    tester,
  ) async {
    final repo = await pumpDialog(tester, category: 'charity');
    await tester.tap(find.byKey(const ValueKey('worship-form-type-false')));
    await tester.pumpAndSettle();
    for (final t in WorshipType.values) {
      expect(find.text(WorshipModel.worshipTypeToArabic(t)), findsWidgets);
    }
    await tester.tap(find.text(WorshipModel.worshipTypeToArabic(WorshipType.boolean_)).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('worship-form-name')), 'كفالة يتيم');
    await tester.tap(find.text('إضافة').last);
    await tester.pumpAndSettle();
    expect(repo.worships.single.iconName, 'charity');
  });

  testWidgets('adding a weekday fast says on which day it will show', (
    tester,
  ) async {
    await pumpDialog(tester, category: 'fasting');
    await tester.enterText(
      find.byKey(const ValueKey('worship-form-name')),
      'الاثنين',
    );
    await tester.tap(find.text('إضافة').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('يوم الاثنين فقط'), findsOneWidget);
  });
}
