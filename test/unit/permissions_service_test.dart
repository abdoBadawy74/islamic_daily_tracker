import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_daily_tracker/core/services/permissions_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.islamictracker/adhan_alarm');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<List<String>> run({required bool unrestricted}) async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'isIgnoringBatteryOptimizations'
          ? unrestricted
          : true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await PermissionsService.openBatterySettingsIfRestricted();
    return calls;
  }

  test('battery restricted: opens the system battery settings', () async {
    expect(await run(unrestricted: false), contains('openBatterySettings'));
  });

  test('battery already unrestricted: does not open settings', () async {
    expect(
      await run(unrestricted: true),
      isNot(contains('openBatterySettings')),
    );
  });
}
