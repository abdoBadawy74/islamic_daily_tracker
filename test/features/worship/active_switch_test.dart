import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/theme/app_theme.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/screens/worship_screen.dart';

import '../home/home_test_fakes.dart';

void main() {
  testWidgets('the thumb of an active switch is visible on its track', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrapApp(
        Theme(data: AppTheme.lightTheme, child: const WorshipScreen()),
        homeOverrides(
          worships: FakeWorshipRepository([worship('a', 'صيام')]),
          selectedDate: DateTime(2026, 12, 21),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final finder = find.byKey(const ValueKey('worship-active-switch'));
    final sw = tester.widget<Switch>(finder);
    expect(sw.value, isTrue);
    final theme = Theme.of(tester.element(finder)).switchTheme;
    const on = {WidgetState.selected};
    final thumb = sw.activeThumbColor ?? theme.thumbColor!.resolve(on);
    expect(thumb, isNot(theme.trackColor!.resolve(on)));
  });
}
