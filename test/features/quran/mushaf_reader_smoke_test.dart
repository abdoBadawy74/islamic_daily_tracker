import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/features/quran/data/surah_data.dart';
import 'package:islamic_daily_tracker/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:islamic_daily_tracker/features/quran/services/quran_library_bootstrap.dart';
import 'package:quran_library/quran_library.dart' as ql;

/// Smoke test: opens سورة الإخلاص in the quran_library-backed reader, taps
/// the page and checks that our overlay names the surah that was opened
/// (page 604 also holds الفلق and الناس).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('quran_smoke_');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tmp.path,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => call.method == 'check' ? <String>['wifi'] : null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (call) async => null,
    );
    // quran_library's own (hidden) player.
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.ryanheise.just_audio.methods'),
      (call) async => <String, dynamic>{},
    );
  });

  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets('the basmala is no wider than the ayah lines (الأنعام)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      for (final (family, file) in const [
        ('bismillah', 'vertopal.com_QCF_Bismillah-Regular.ttf'),
        ('surahName', 'surah_name_naskh.ttf'),
      ]) {
        const root = 'packages/quran_library';
        await (FontLoader('$root/$family')
              ..addFont(rootBundle.load('$root/assets/fonts/$file')))
            .load();
      }
      final done = Completer<void>();
      runZonedGuarded(
        () async {
          await QuranLibraryBootstrap.ensureInitialized();
          done.complete();
        },
        (e, _) {
          if (!done.isCompleted && !QuranLibraryBootstrap.isReady) {
            done.completeError(e);
          }
        },
      );
      await done.future.timeout(const Duration(seconds: 90));
    });

    final origOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      origOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = origOnError);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SurahDetailScreen(
              surah: QuranData.surahs.firstWhere((s) => s.number == 6),
            ),
          ),
        ),
      ),
    );
    final basmala = find.descendant(
      of: find.byType(ql.BasmallahWidget),
      matching: find.byType(RichText),
    );
    for (var i = 0; i < 50 && basmala.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(basmala, findsOneWidget);
    final column = find
        .ancestor(
          of: find.byType(ql.BasmallahWidget),
          matching: find.byType(Column),
        )
        .first;
    final lines = find.descendant(
      of: column,
      matching: find.byType(ql.QpcV4RichTextLine),
    );
    final widest = lines
        .evaluate()
        .map((e) => tester.getSize(find.byWidget(e.widget)).width)
        .reduce((a, b) => a > b ? a : b);
    expect(tester.getSize(basmala).width, lessThan(widest));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('opens الإخلاص on page 604 and the overlay names it', (
    tester,
  ) async {
    // The library's audio controller initializes media-session / artwork
    // cache plugins in the background; they have no implementation in a
    // widget test, so their late errors are collected instead of failing.
    final backgroundErrors = <Object>[];
    await tester.runAsync(() {
      final done = Completer<void>();
      runZonedGuarded(
        () async {
          await QuranLibraryBootstrap.ensureInitialized().timeout(
            const Duration(seconds: 90),
          );
          done.complete();
        },
        (e, _) {
          if (!done.isCompleted && !QuranLibraryBootstrap.isReady) {
            done.completeError(e);
          } else {
            backgroundErrors.add(e);
          }
        },
      );
      return done.future;
    });
    expect(QuranLibraryBootstrap.isReady, isTrue);
    expect(QuranLibraryBootstrap.pageOfAyah(112, 1), 604);
    expect(QuranLibraryBootstrap.pageOfAyah(2, 255), 42);
    final onPage = QuranLibraryBootstrap.ayahsOnPage(604);
    expect(onPage.first, (surah: 112, ayah: 1));
    expect(onPage.last, (surah: 114, ayah: 6));

    // The library's page chrome uses fonts that widget tests don't load
    // (glyphs fall back to the wide test font), which can overflow; that is
    // a test-font artifact, not a layout bug in our overlay.
    final origOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      origOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = origOnError);

    final ikhlas = QuranData.surahs.firstWhere((s) => s.number == 112);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SurahDetailScreen(surah: ikhlas),
          ),
        ),
      ),
    );

    // Let the reader await init, then the page fonts load.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('mushaf_library_view')), findsOneWidget);
    expect(
      find.text('سورة الإخلاص'),
      findsNothing,
      reason: 'overlay starts hidden',
    );
    expect(find.byKey(const ValueKey('mushaf_hint')), findsOneWidget);
    expect(find.textContaining('الإخلاص'), findsWidgets);

    await tester.tapAt(tester.getCenter(find.byType(Scaffold).last));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('سورة الإخلاص'), findsOneWidget);
    expect(find.text('سورة الناس'), findsNothing);
    expect(find.byTooltip('حفظ العلامة المرجعية'), findsOneWidget);
    expect(find.byKey(const ValueKey('mushaf_hint')), findsNothing);

    // Previous page (RTL: points right) selects the first surah of page 603.
    await tester.tap(find.byKey(const ValueKey('mushaf_prev_page')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('سورة الكافرون'), findsOneWidget);

    // Close the reader so its timers and audio callbacks are disposed.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
  });
}
