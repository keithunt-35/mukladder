import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// True when the phone has no network connection at all.
///
/// A Wi-Fi or mobile connection does not prove the internet is reachable,
/// so this only drives a hint; Firestore keeps working from its offline
/// cache and syncs queued writes when the connection returns.
bool isOffline(List<ConnectivityResult> results) =>
    results.isEmpty || results.every((r) => r == ConnectivityResult.none);

/// Emits whether the phone is online. Assumes online if the platform cannot
/// report connectivity.
final onlineStatusProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  try {
    yield !isOffline(await connectivity.checkConnectivity());
    yield* connectivity.onConnectivityChanged.map((r) => !isOffline(r));
  } on Object {
    yield true;
  }
});
