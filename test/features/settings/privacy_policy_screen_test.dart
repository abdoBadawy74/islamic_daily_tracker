import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/features/settings/presentation/screens/privacy_policy_screen.dart';

void main() {
  testWidgets('privacy policy shows every section on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: PrivacyPolicyScreen(),
        ),
      ),
    );
    for (final (title, _) in PrivacyPolicyScreen.sections) {
      await tester.scrollUntilVisible(find.text(title), 150);
      expect(find.text(title), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
