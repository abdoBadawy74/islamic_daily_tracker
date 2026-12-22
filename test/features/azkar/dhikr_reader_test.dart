import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/hisn_chapter_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/utils/repetition_parser.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/widgets/dhikr_page_reader.dart';

class _FakeRepo implements AzkarRepository {
  _FakeRepo(List<AzkarItem> seed) : items = {for (final i in seed) i.id: i};

  final Map<String, AzkarItem> items;
  int incrementCalls = 0;

  @override
  Future<bool> ensureDailyReset(DateTime today) async => false;

  @override
  Future<int?> incrementItemCount(String itemId) async {
    incrementCalls++;
    final i = items[itemId]!;
    final next = (i.currentCount + 1).clamp(0, i.repetitions);
    items[itemId] = i.copyWith(currentCount: next);
    return next;
  }

  @override
  Future<List<AzkarItem>> getItemsByCategory(String categoryId) async =>
      items.values.where((i) => i.categoryId == categoryId).toList();

  @override
  Future<void> updateItemCount(String itemId, int newCount) async =>
      items[itemId] = items[itemId]!.copyWith(currentCount: newCount);

  @override
  Future<void> resetCategoryCounts(String categoryId) async =>
      items.updateAll((_, v) => v.copyWith(currentCount: 0));

  @override
  Future<TasbihState?> loadTasbihState() async => null;
  @override
  Future<void> saveTasbihState(TasbihState state) async {}
  @override
  Future<List<AzkarCategory>> getCategories() async => const [];
  @override
  Future<List<AzkarItem>> getAllItems() async => items.values.toList();
  @override
  Future<List<AzkarProgress>> getProgressByDate(DateTime date) async =>
      const [];
  @override
  Future<void> saveProgress(AzkarProgress progress) async {}
  @override
  Future<void> resetDailyProgress(DateTime date) async {}
}

/// Manually advanced clock for the tap debouncer.
class _Clock {
  DateTime t = DateTime(2026, 1, 1, 8);
  DateTime now() => t;
  void advance(int ms) => t = t.add(Duration(milliseconds: ms));
}

const _cat = AzkarCategory(id: 'c', name: 'أذكار الصباح');

Widget _wrap(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    ),
  );
}

Future<void> _tapPage(WidgetTester t, int index, _Clock clock) async {
  clock.advance(200);
  await t.tap(find.byKey(ValueKey('dhikr_reader_page_$index')));
  await t.pump();
}

/// Waits out the short beat before auto-advance and the page animation.
Future<void> _settleAdvance(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 400));
  await t.pumpAndSettle();
}

void main() {
  late _FakeRepo repo;
  late _Clock clock;

  setUp(() {
    clock = _Clock();
    repo = _FakeRepo(const [
      AzkarItem(id: 'a', categoryId: 'c', text: 'سبحان الله', repetitions: 3),
      AzkarItem(id: 'b', categoryId: 'c', text: 'الحمد لله', repetitions: 1),
    ]);
  });

  Future<void> pumpAzkar(WidgetTester t) async {
    await t.pumpWidget(
      _wrap(
        AzkarDetailScreen(category: _cat, debugNow: clock.now),
        overrides: [azkarRepositoryProvider.overrideWithValue(repo)],
      ),
    );
    await t.pumpAndSettle();
  }

  int currentPage(WidgetTester t) =>
      t.state<DhikrPageReaderState>(find.byType(DhikrPageReader)).currentPage;

  testWidgets('tapping the page counts and auto-advances when done', (t) async {
    await pumpAzkar(t);
    expect(find.text('سبحان الله'), findsOneWidget);

    await _tapPage(t, 0, clock);
    await _tapPage(t, 0, clock);
    expect(repo.items['a']!.currentCount, 2);
    expect(currentPage(t), 0, reason: 'not done yet, stays');

    await _tapPage(t, 0, clock);
    expect(repo.items['a']!.currentCount, 3);
    // Short beat, then a gentle page animation.
    await t.pump(const Duration(milliseconds: 200));
    expect(currentPage(t), 0);
    await _settleAdvance(t);
    expect(currentPage(t), 1, reason: 'auto-advanced to the next dhikr');

    // Last item: one tap completes it and shows the completion page.
    await _tapPage(t, 1, clock);
    await _settleAdvance(t);
    expect(repo.items['b']!.currentCount, 1);
    expect(
      find.byKey(const ValueKey('dhikr_reader_completion')),
      findsOneWidget,
    );
    expect(find.text('تقبّل الله منك'), findsOneWidget);
  });

  testWidgets(
    'very fast duplicate taps are debounced, normal fast taps count',
    (t) async {
      await pumpAzkar(t);
      final page = find.byKey(const ValueKey('dhikr_reader_page_0'));

      clock.advance(200);
      await t.tap(page);
      await t.pump();
      clock.advance(20); // duplicate fire
      await t.tap(page);
      await t.pump();
      expect(repo.items['a']!.currentCount, 1);

      clock.advance(120); // genuinely fast counting
      await t.tap(page);
      await t.pump();
      expect(repo.items['a']!.currentCount, 2);
    },
  );

  testWidgets('scrolling or swiping does not count', (t) async {
    await pumpAzkar(t);
    clock.advance(500);
    await t.drag(find.text('سبحان الله'), const Offset(0, -200));
    await t.pumpAndSettle();
    expect(repo.incrementCalls, 0);

    // Swipe to the next page (RTL: next page is to the left → drag right).
    clock.advance(500);
    await t.fling(
      find.byKey(const ValueKey('dhikr_reader_page_0')),
      const Offset(400, 0),
      1000,
    );
    await t.pumpAndSettle();
    expect(currentPage(t), 1);
    expect(repo.incrementCalls, 0);
  });

  testWidgets('reset button does not count and zeroes the item', (t) async {
    await pumpAzkar(t);
    await _tapPage(t, 0, clock);
    expect(repo.items['a']!.currentCount, 1);
    clock.advance(500);
    await t.tap(find.byKey(const ValueKey('dhikr_reset_0')));
    await t.pumpAndSettle();
    expect(repo.items['a']!.currentCount, 0);
    expect(repo.incrementCalls, 1);
  });

  testWidgets('Hisn al-Muslim: tap to count with parsed repetitions', (
    t,
  ) async {
    await t.pumpWidget(
      _wrap(
        HisnChapterDetailScreen(
          debugNow: clock.now,
          chapter: const HisnChapter(
            title: 'أذكار الصباح',
            texts: ['دعاء أول (ثلاث مرات)', 'دعاء ثانٍ'],
            footnotes: ['', ''],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    int page() =>
        t.state<DhikrPageReaderState>(find.byType(DhikrPageReader)).currentPage;

    await _tapPage(t, 0, clock);
    await _tapPage(t, 0, clock);
    await t.pumpAndSettle();
    expect(page(), 0);
    await _tapPage(t, 0, clock);
    await _settleAdvance(t);
    expect(page(), 1);
    await _tapPage(t, 1, clock);
    await _settleAdvance(t);
    expect(
      find.byKey(const ValueKey('dhikr_reader_completion')),
      findsOneWidget,
    );
  });

  test('RepetitionParser reads counts written in the text', () {
    expect(RepetitionParser.parse('نص (ثلاث مرات)'), 3);
    expect(RepetitionParser.parse('نص ( مائة مرة إذا أصبح )'), 100);
    expect(RepetitionParser.parse('نص (ثلاثاً وثلاثين)'), 33);
    expect(RepetitionParser.parse('نص ( سبع مرات )'), 7);
    expect(RepetitionParser.parse('نص (عشر مرات)'), 10);
    expect(RepetitionParser.parse('نص (أو مرة واحدة عند الكسل)'), 1);
    expect(RepetitionParser.parse('نص بلا عدد (رواه مسلم)'), 1);
  });

  test('TapDebouncer', () {
    var now = DateTime(2026);
    final d = TapDebouncer(now: () => now);
    expect(d.accept(), isTrue);
    now = now.add(const Duration(milliseconds: 30));
    expect(d.accept(), isFalse);
    now = now.add(const Duration(milliseconds: 90));
    expect(d.accept(), isTrue);
  });
}
