import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

import '../data/demo_auth_service.dart';
import '../data/firebase_auth_service.dart';
import '../domain/app_user.dart';
import '../domain/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  if (defaultTargetPlatform != TargetPlatform.android) {
    return DemoAuthService();
  }
  return FirebaseAuthService();
});

final authStateProvider = StreamProvider<AppUser?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

final currentUserProvider = Provider<AppUser?>((ref) {
  return ref
      .watch(authStateProvider)
      .maybeWhen(data: (user) => user, orElse: () => null);
});

/// Whether the signed-in user's email is verified (always true in demo mode).
final emailVerifiedProvider = FutureProvider<bool>((ref) {
  final userId = ref.watch(currentUserProvider.select((user) => user?.id));
  if (userId == null) return false;
  return ref.watch(authServiceProvider).refreshEmailVerified();
});
