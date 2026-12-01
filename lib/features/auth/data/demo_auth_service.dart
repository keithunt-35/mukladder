import 'dart:typed_data';

import '../domain/app_user.dart';
import '../domain/auth_service.dart';

class DemoAuthService implements AuthService {
  @override
  Stream<AppUser?> get authStateChanges => Stream.value(
    const AppUser(
      id: 'demo-player-1',
      displayName: 'Tugume Keith',
      role: AppRole.player,
    ),
  );

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async => const AppUser(
    id: 'demo-player-1',
    displayName: 'Tugume Keith',
    role: AppRole.player,
  );

  @override
  Future<AppUser> register({
    required String email,
    required String password,
    required String displayName,
    Uint8List? profilePhoto,
  }) async => AppUser(
    id: 'demo-player-1',
    displayName: displayName,
    role: AppRole.player,
  );

  @override
  Future<AppUser> updateProfilePhoto({required Uint8List profilePhoto}) async {
    throw UnsupportedError('Profile photo uploads require Firebase.');
  }

  @override
  Future<void> recordActivity() async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> sendPasswordReset({required String email}) async {}

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<bool> refreshEmailVerified() async => true;
}
