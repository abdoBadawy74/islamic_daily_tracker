import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';

// Local QA harness only (not for commit). Saves screenshots next to the repo.
Future<void> main() => integrationDriver(
      onScreenshot: (name, bytes, [args]) async {
        final f = File('../screenshots/it/$name.png');
        await f.create(recursive: true);
        await f.writeAsBytes(bytes);
        return true;
      },
    );
