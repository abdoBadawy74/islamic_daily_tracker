import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/providers.dart';
import 'package:islamic_daily_tracker/data/models/azkar_model.dart';
import 'package:islamic_daily_tracker/domain/repositories/azkar_repository.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_detail_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/azkar_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/electronic_tasbih_screen.dart';
import 'package:islamic_daily_tracker/features/azkar/presentation/screens/hisn_chapter_detail_screen.dart';

class _Repo implements AzkarRepository {
  final items = <String, AzkarItem>{
    'a': AzkarItem(
      id: 'a',
      categoryId: 'c',
      text: List.filled(40, 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ').join(' '),
      repetitions: 100,
      source: 'رواه مسلم',
      virtue: 'من قالها مائة مرة حطت خطاياه وإن كانت مثل زبد البحر',
    ),
  };
  @override
  Future<bool> ensureDailyReset(DateTime today) async => false;
  @override
  Future<List<AzkarItem>> getItemsByCategory(String categoryId) async =>
      items.values.toList();
  @override
  Future<TasbihState?> loadTasbihState() async => null;
  @override
  Future<void> saveTasbihState(TasbihState state) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> pumpAt14(WidgetTester t, Widget child) async {
    t.view.physicalSize = const Size(360 * 3, 640 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [azkarRepositoryProvider.overrideWithValue(_Repo())],
      child: MaterialApp(
        builder: (context, w) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.4)),
          child: Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
        home: child,
      ),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('azkar home has no overflow at 1.4x', (t) async {
    await pumpAt14(t, const AzkarScreen());
    expect(t.takeException(), isNull);
  });

  testWidgets('reader has no overflow at 1.4x', (t) async {
    await pumpAt14(
        t, const AzkarDetailScreen(category: AzkarCategory(id: 'c', name: 'أذكار الصباح والمساء')));
    expect(t.takeException(), isNull);
    expect(find.text('0 من 100'), findsOneWidget);
  });

  testWidgets('hisn reader has no overflow at 1.4x', (t) async {
    await pumpAt14(
      t,
      const HisnChapterDetailScreen(
        chapter: HisnChapter(
          title: 'الذكر عند الخروج من المنزل',
          texts: ['بِسْمِ اللهِ، تَوَكَّلْتُ عَلَى اللهِ (ثلاث مرات)'],
          footnotes: ['أبو داود والترمذي'],
        ),
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('tasbih has no overflow at 1.4x', (t) async {
    await pumpAt14(t, const ElectronicTasbihScreen());
    expect(t.takeException(), isNull);
  });
}
