import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/utils/date_utils.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/data/models/worship_model.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/fasting_category_screen.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/home_screen.dart';
import 'package:islamic_daily_tracker/features/home/presentation/screens/prayer_category_screen.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/date_header_widget.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';
import 'package:islamic_daily_tracker/features/worship/presentation/screens/worship_screen.dart';

import 'home_test_fakes.dart';

const _longCity =
    'حي الشيخ زايد الجديد، مدينة السادس من أكتوبر، محافظة الجيزة، جمهورية مصر العربية';

List<WorshipModel> _worships() => [
  worship(
    'nawafil',
    'النوافل والسنن الرواتب قبل وبعد الصلوات المفروضة',
    category: 'prayer',
    type: WorshipType.counter,
    target: 12,
  ),
  worship('witr', 'الوتر', category: 'prayer'),
  worship(
    'wird',
    'ورد القرآن',
    category: 'quran',
    type: WorshipType.quantity,
    target: 4,
  ),
  worship('mon', 'صيام الاثنين', seedKey: 'fast_monday'),
  worship('qada', 'قضاء رمضان', type: WorshipType.counter, target: 6),
];

Widget _scaled(Widget child, List<Override> overrides, {double scale = 1.4}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        builder: (context, w) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
        home: child,
      ),
    );

void main() {
  final today = AppDateUtils.getDateOnly(DateTime.now());


  Future<void> setPhone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('date header: previous on the right (→), next on the left (←)', (
    tester,
  ) async {
    await setPhone(tester);
    final container = ProviderContainer(
      overrides: homeOverrides(
        worships: FakeWorshipRepository([]),
        selectedDate: today,
      ),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: DateHeaderWidget()),
          ),
        ),
      ),
    );
    await tester.pump();

    final prev = find.byKey(const ValueKey('date-prev'));
    final next = find.byKey(const ValueKey('date-next'));
    expect(tester.getCenter(prev).dx, greaterThan(tester.getCenter(next).dx));
    expect(
      tester.widget<FaIcon>(find.descendant(of: prev, matching: find.byType(FaIcon))).icon,
      FontAwesomeIcons.chevronRight.data,
    );
    expect(
      tester.widget<FaIcon>(find.descendant(of: next, matching: find.byType(FaIcon))).icon,
      FontAwesomeIcons.chevronLeft.data,
    );
    // Today: next would be the future.
    expect(tester.widget<IconButton>(next).onPressed, isNull);

    await tester.tap(prev);
    await tester.pump();
    expect(container.read(selectedDateProvider), AppDateUtils.addDays(today, -1));
    expect(tester.widget<IconButton>(next).onPressed, isNotNull);
    await tester.tap(next);
    await tester.pump();
    expect(container.read(selectedDateProvider), today);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home renders at 1.4x text with a long location, no overflow', (
    tester,
  ) async {
    await setPhone(tester);
    await tester.pumpWidget(
      _scaled(
        const HomeScreen(),
        homeOverrides(
          worships: FakeWorshipRepository(_worships()),
          settings: FakeSettingsRepository(
            const AppSettings(locationName: _longCity),
          ),
          selectedDate: today,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final loc = find.descendant(
      of: find.byKey(const ValueKey('prayer-times-location')),
      matching: find.text(_longCity),
    );
    expect(loc, findsOneWidget);
    expect(tester.widget<Text>(loc).maxLines, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('category screens and management render at 1.4x', (tester) async {
    await setPhone(tester);
    for (final screen in const <Widget>[
      PrayerCategoryScreen(),
      FastingCategoryScreen(),
      WorshipScreen(),
    ]) {
      await tester.pumpWidget(
        _scaled(
          screen,
          homeOverrides(
            worships: FakeWorshipRepository(_worships()),
            selectedDate: DateTime(2026, 12, 21),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '${screen.runtimeType}');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
