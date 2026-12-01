import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/app/platform/connectivity.dart';

void main() {
  test('offline only when no connection type is available', () {
    expect(isOffline([ConnectivityResult.none]), isTrue);
    expect(isOffline(const []), isTrue);
    expect(isOffline([ConnectivityResult.wifi]), isFalse);
    expect(
      isOffline([ConnectivityResult.none, ConnectivityResult.mobile]),
      isFalse,
    );
  });
}
