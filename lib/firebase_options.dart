import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDKOLPGFflz7XL1lNi7GLjnswI7fa5Xgug',
    appId: '1:503098950567:android:71ecd95fe31c032f35ec82',
    messagingSenderId: '503098950567',
    projectId: 'mihrab-altaah-2026',
    storageBucket: 'mihrab-altaah-2026.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyC-t077jV8b030uhNQGERSYmzIBDmU_AOA',
    appId: '1:503098950567:ios:1703d7315bc122ee35ec82',
    messagingSenderId: '503098950567',
    projectId: 'mihrab-altaah-2026',
    storageBucket: 'mihrab-altaah-2026.firebasestorage.app',
    iosBundleId: 'com.islamictracker.islamicDailyTracker',
  );
}
