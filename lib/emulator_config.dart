// Emulator configuration for local development.
//
// Debug mobile builds connect to the Firebase Emulator Suite by default so
// demo and test activity cannot touch the real project. To run a debug build
// against the deployed Firebase project instead, launch with:
//   flutter run --dart-define=USE_FIREBASE_EMULATOR=false

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart'
    show kDebugMode, defaultTargetPlatform, TargetPlatform;

class EmulatorConfig {
  /// Whether debug builds use the local Auth / Firestore / Functions /
  /// Storage emulators. Override at launch with
  /// --dart-define=USE_FIREBASE_EMULATOR=false. Release builds never do.
  static const bool useEmulator = bool.fromEnvironment(
    'USE_FIREBASE_EMULATOR',
    defaultValue: true,
  );

  /// For a physical device, pass the Mac LAN address with
  /// --dart-define=FIREBASE_EMULATOR_HOST=....
  static const String _hostOverride = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '',
  );

  static String get host {
    if (_hostOverride.isNotEmpty) {
      return _hostOverride;
    }
    return defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
  }

  static const int firestorePort = 8080;
  static const int authPort = 9099;
  static const int functionsPort = 5001;
  static const int storagePort = 9199;
}

Future<void> setupEmulators() async {
  if (!EmulatorConfig.useEmulator) {
    return;
  }

  // Only wire emulators from debug mobile builds.
  if (!kDebugMode ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }

  try {
    FirebaseFirestore.instance.useFirestoreEmulator(
      EmulatorConfig.host,
      EmulatorConfig.firestorePort,
    );
    await FirebaseAuth.instance.useAuthEmulator(
      EmulatorConfig.host,
      EmulatorConfig.authPort,
    );
    FirebaseFunctions.instance.useFunctionsEmulator(
      EmulatorConfig.host,
      EmulatorConfig.functionsPort,
    );
    FirebaseStorage.instance.useStorageEmulator(
      EmulatorConfig.host,
      EmulatorConfig.storagePort,
    );

    // Clear persistence so cached production data cannot leak into emulator runs.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );

    if (kDebugMode) {
      // ignore: avoid_print
      print('Firebase Emulators connected at ${EmulatorConfig.host}:');
      // ignore: avoid_print
      print('  Auth ${EmulatorConfig.authPort}');
      // ignore: avoid_print
      print('  Firestore ${EmulatorConfig.firestorePort}');
      // ignore: avoid_print
      print('  Functions ${EmulatorConfig.functionsPort}');
      // ignore: avoid_print
      print('  Storage ${EmulatorConfig.storagePort}');
    }
  } catch (error) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('Error setting up emulators: $error');
    }
  }
}
