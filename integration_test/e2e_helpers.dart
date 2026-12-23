import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:islamic_daily_tracker/data/datasources/local/database_helper.dart';
import 'package:islamic_daily_tracker/features/home/presentation/widgets/daily_worship_card.dart';

/// Small helpers shared by the end-to-end tests.
class E2E {
  E2E(this.t, this.binding);

  final WidgetTester t;
  final IntegrationTestWidgetsFlutterBinding binding;
  final errors = <String>[];
  void Function(FlutterErrorDetails)? _orig;
  int _shot = 0;

  /// Records framework errors (exceptions, layout overflows) instead of
  /// failing immediately, so one run reports everything it finds.
  void captureErrors() {
    _orig = FlutterError.onError;
    FlutterError.onError = (d) {
      // Test failures (expect/finder errors) must reach the test framework.
      if (d.library == 'Flutter test framework') {
        _orig?.call(d);
        return;
      }
      final msg = d.exceptionAsString().split('\n').first;
      final key = '${d.library}: $msg';
      if (!errors.contains(key)) {
        // First occurrence: print where it came from (widget + location).
        final detail = d.toString().split('\n').where((l) =>
            l.contains('relevant error-causing widget') ||
            l.contains('wrapped in') ||
            l.contains('title:') ||
            l.contains('file:///') ||
            l.contains('lib/')).take(10).join('\n');
        debugPrint('E2E FLUTTER-ERROR $key\n$detail');
        debugPrint('E2E FULL ${d.toString().split('\n').take(60).join(' ¦ ')}');
      }
      errors.add(key);
    };
  }

  void expectNoErrors() {
    FlutterError.onError = _orig;
    expect(errors.toSet(), isEmpty, reason: 'Framework errors during the run');
  }

  /// Stretches every pause on slow emulators: `--dart-define=E2E_SLOW=3`.
  static const _slow = int.fromEnvironment('E2E_SLOW', defaultValue: 1);

  Future<void> wait([int ms = 600]) async {
    final end = DateTime.now().add(Duration(milliseconds: ms * _slow));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  /// Waits for the main shell; returns how long the splash took.
  Future<Duration> waitForHome({bool dismissPermissions = true}) async {
    final start = DateTime.now();
    for (var i = 0; i < 200; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (find.byType(BottomNavigationBar).evaluate().isNotEmpty) break;
    }
    final took = DateTime.now().difference(start);
    expect(find.byType(BottomNavigationBar), findsOneWidget,
        reason: 'App never reached the main shell');
    // The permissions dialog opens only after the app has read its settings and
    // the OS permission state, so wait for the outcome, not for a fixed time.
    for (var i = 0; i < 40; i++) {
      if (find.text('لاحقاً').evaluate().isNotEmpty) break;
      final handled = await q(
          "SELECT value FROM app_settings WHERE key='permissions_prompt_handled'");
      if (handled.isNotEmpty && handled.first['value'] == '1') break;
      await wait(500);
    }
    await wait(1200);
    if (dismissPermissions && find.text('لاحقاً').evaluate().isNotEmpty) {
      await t.tap(find.text('لاحقاً'));
      await wait(800);
    }
    return took;
  }

  Future<void> shot(String name) async {
    _shot++;
    final n = '${_shot.toString().padLeft(2, '0')}_$name';
    try {
      await binding.takeScreenshot(n);
    } catch (e) {
      debugPrint('E2E screenshot failed for $n: $e');
    }
  }

  Future<List<Map<String, Object?>>> q(String sql) async =>
      (await DatabaseHelper().database).rawQuery(sql);

  Finder card(String name) => find.ancestor(
      of: find.text(name), matching: find.byType(DailyWorshipCard));

  Future<void> tap(Finder f, {int settle = 900}) async {
    await t.ensureVisible(f.first);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(f.first, warnIfMissed: false);
    await wait(settle);
  }

  Future<void> tapText(String s, {int settle = 900}) =>
      tap(find.text(s), settle: settle);

  Future<void> tab(String label) async {
    await t.tap(
        find.descendant(
            of: find.byType(BottomNavigationBar), matching: find.text(label)),
        warnIfMissed: false);
    await wait(1500);
  }

  Future<void> back() async {
    await t.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await wait(800);
  }

  Future<void> scroll([double dy = -500]) async {
    final s = find.byType(Scrollable);
    if (s.evaluate().isEmpty) return;
    await t.drag(s.first, Offset(0, dy), warnIfMissed: false);
    await wait(600);
  }

  Future<Object?> recordValue(String worship, {String col = 'current_value'}) async {
    final r = await q(
        "SELECT r.$col v FROM daily_records r JOIN worships w ON w.id=r.worship_id "
        "WHERE w.name='$worship' AND r.date=date('now','localtime')");
    return r.isEmpty ? null : r.first['v'];
  }
}
