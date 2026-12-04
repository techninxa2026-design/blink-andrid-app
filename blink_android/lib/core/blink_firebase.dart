import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Android's generated Google Services resources supply the default options.
/// Blink's existing authentication, API and notification ledger remain independent.
class BlinkFirebase {
  static bool _available = false;
  static bool get available => _available;

  static Future<void> initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp();
      _available = true;
    } catch (_) {
      // A development build without a matching google-services.json remains usable.
      // Never substitute another application's Firebase credentials.
      debugPrint('Blink Firebase is not initialized. Check Android configuration.');
    }
  }
}
