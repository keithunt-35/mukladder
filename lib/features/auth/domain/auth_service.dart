import 'dart:typed_data';

import 'app_user.dart';

abstract interface class AuthService {
  Stream<AppUser?> get authStateChanges;

  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser> register({
    required String email,
    required String password,
    required String displayName,
    Uint8List? profilePhoto,
  });

  Future<AppUser> updateProfilePhoto({required Uint8List profilePhoto});

  Future<void> recordActivity();

  Future<void> signOut();

  /// Emails a password-reset link. Completes normally whether or not an
  /// account exists for [email], so the app never reveals who is a member.
  Future<void> sendPasswordReset({required String email});

  /// Permanently deletes the signed-in account through the server
  /// (`deleteMyAccount`), then signs out.
  Future<void> deleteAccount();

  /// Sends (or re-sends) the verification email to the signed-in user.
  Future<void> sendEmailVerification();

  /// Reloads the signed-in user and reports whether their email is
  /// verified. When it is, the ID token is refreshed so server functions
  /// see `email_verified: true`.
  Future<bool> refreshEmailVerified();
}
