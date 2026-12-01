import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Stores this device's push token under the signed-in user so the backend
/// can deliver push notifications for their in-app notifications.
abstract interface class PushTokenRepository {
  /// Saves the current device token for [userId] and keeps it fresh.
  Future<void> register(String userId);

  /// Removes this device's token for [userId]. Call before signing out so a
  /// shared phone stops receiving the previous user's notifications.
  Future<void> unregister(String userId);
}

/// Used when Firebase is not initialised (tests, desktop, web).
class NoopPushTokenRepository implements PushTokenRepository {
  const NoopPushTokenRepository();

  @override
  Future<void> register(String userId) async {}

  @override
  Future<void> unregister(String userId) async {}
}

/// Stores tokens at `users/{uid}/pushTokens/{token}`.
class FirestorePushTokenRepository implements PushTokenRepository {
  FirestorePushTokenRepository({
    FirebaseFirestore? firestore,
    FirebaseMessaging? messaging,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _messaging = messaging ?? FirebaseMessaging.instance;

  final FirebaseFirestore _firestore;
  final FirebaseMessaging _messaging;
  StreamSubscription<String>? _refreshSubscription;

  CollectionReference<Map<String, dynamic>> _tokens(String userId) =>
      _firestore.collection('users').doc(userId).collection('pushTokens');

  Future<void> _save(String userId, String token) {
    return _tokens(userId).doc(token).set({
      'token': token,
      'platform': defaultTargetPlatform.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> register(String userId) async {
    final token = await _messaging.getToken();
    if (token == null || token.isEmpty) {
      return;
    }
    await _save(userId, token);
    await _refreshSubscription?.cancel();
    _refreshSubscription = _messaging.onTokenRefresh.listen(
      (fresh) => unawaited(_save(userId, fresh)),
    );
  }

  @override
  Future<void> unregister(String userId) async {
    await _refreshSubscription?.cancel();
    _refreshSubscription = null;
    final token = await _messaging.getToken();
    if (token == null || token.isEmpty) {
      return;
    }
    await _tokens(userId).doc(token).delete();
  }
}

PushTokenRepository createPushTokenRepository() {
  final mobile =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (kIsWeb || !mobile || Firebase.apps.isEmpty) {
    return const NoopPushTokenRepository();
  }
  return FirestorePushTokenRepository();
}
