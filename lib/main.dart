import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'app/app.dart';
import 'emulator_config.dart';
import 'features/notifications/data/firebase_messaging_service.dart';
import 'firebase_options.dart';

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
