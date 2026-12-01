import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'app/app.dart';
import 'emulator_config.dart';
import 'features/notifications/data/firebase_messaging_service.dart';
import 'firebase_options.dart';

/// App Check proves requests come from this app on a genuine device
/// (Play Integrity / DeviceCheck in release; a debug token in debug builds,
/// which must be registered in Firebase Console). Enforcement is switched
/// on separately, per ADR-021.
Future<void> _activateAppCheck() async {
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kReleaseMode
          ? const AndroidPlayIntegrityProvider()
          : const AndroidDebugProvider(),
      providerApple: kReleaseMode
          ? const AppleDeviceCheckProvider()
          : const AppleDebugProvider(),
    );
  } catch (error) {
    // Without App Check the app still works while enforcement is off.
    debugPrint('App Check activation skipped: $error');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Show the bundled font's licence on Flutter's licences page.
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/inter/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Inter font'], text);
  });
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      await setupEmulators();
      await _activateAppCheck();
    } on FirebaseException catch (error) {
      // Log the error but continue to allow the app to run in offline/demo mode
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          context: ErrorDescription('Firebase initialization'),
        ),
      );
    }

    try {
      await FirebaseMessagingService().initialize();
    } catch (error) {
      debugPrint('FCM initialization skipped in emulator/offline: $error');
    }
  }
  runApp(const ProviderScope(child: MukladderApp()));
}
