import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/features/splash/presentation/screens/splash_screen.dart';

void main() {
  test('never waits longer than maxWait for slow work', () async {
    final sw = Stopwatch()..start();
    await runSplashTasks(
      Completer<void>().future, // never completes (e.g. a permission prompt)
      minDisplay: const Duration(milliseconds: 10),
      maxWait: const Duration(milliseconds: 150),
    );
    sw.stop();
    expect(sw.elapsedMilliseconds, lessThan(600));
    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(140));
  });

  test('keeps the minimum display time for fast work', () async {
    final sw = Stopwatch()..start();
    await runSplashTasks(
      Future<void>.value(),
      minDisplay: const Duration(milliseconds: 120),
      maxWait: const Duration(milliseconds: 500),
    );
    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(110));
  });

  test('errors in startup work do not propagate', () async {
    await runSplashTasks(
      Future<void>.error(Exception('offline')),
      minDisplay: Duration.zero,
    );
  });
}
