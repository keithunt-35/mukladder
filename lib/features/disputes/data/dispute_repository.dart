import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../domain/disputed_result.dart';

abstract interface class DisputeRepository {
  Stream<List<DisputedResult>> watchDisputes();

  Future<void> resolve({
    required String resultId,
    required DisputeDecision decision,
    required String reason,
    String? correctedScore,
  });
}

class EmptyDisputeRepository implements DisputeRepository {
  const EmptyDisputeRepository();

  @override
  Stream<List<DisputedResult>> watchDisputes() => Stream.value(const []);

  @override
  Future<void> resolve({
    required String resultId,
    required DisputeDecision decision,
    required String reason,
    String? correctedScore,
  }) async {}
}

/// Admin-only: reads disputed results (the rules allow Admins to read all
/// results) and resolves them through the trusted Cloud Function.
class FirebaseDisputeRepository implements DisputeRepository {
  FirebaseDisputeRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  @override
  Stream<List<DisputedResult>> watchDisputes() {
    return _firestore
        .collection('results')
        .where('status', isEqualTo: 'disputed')
        .snapshots()
        .asyncMap(_toDisputes);
  }

  Future<List<DisputedResult>> _toDisputes(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) async {
    if (snapshot.docs.isEmpty) return const [];
    final players = await _firestore.collection('players').get();
    final names = <String, String>{};
    for (final player in players.docs) {
      final name = player.data()['displayName'] as String?;
      if (name == null) continue;
      names[player.id] = name;
      if (player.data()['userId'] case final String userId) {
        names[userId] = name;
      }
    }
    String nameOf(Object? id) => names[id] ?? 'Unknown player';

    final disputes = <DisputedResult>[];
    for (final document in snapshot.docs) {
      final data = document.data();
      final challengeId = data['challengeId'] as String?;
      if (challengeId == null) continue;
      final challenge =
          (await _firestore.collection('challenges').doc(challengeId).get())
              .data();
      if (challenge == null) continue;
      disputes.add(
        DisputedResult(
          resultId: document.id,
          challengerName: nameOf(challenge['challengerId']),
          challengedName: nameOf(challenge['challengedId']),
          submittedByName: nameOf(data['submittedBy']),
          disputedByName: data['reviewedBy'] == null
              ? null
              : nameOf(data['reviewedBy']),
          score: data['score'] as String? ?? '',
          matchDate: _date(challenge['proposedDate']),
          disputedAt: _date(data['reviewedAt']),
        ),
      );
    }
    disputes.sort(
      (a, b) =>
          (a.disputedAt ?? DateTime(0)).compareTo(b.disputedAt ?? DateTime(0)),
    );
    return disputes;
  }

  @override
  Future<void> resolve({
    required String resultId,
    required DisputeDecision decision,
    required String reason,
    String? correctedScore,
  }) async {
    try {
      await _functions.httpsCallable('resolveDisputedResult').call({
        'resultId': resultId,
        'decision': decision.wireName,
        'reason': reason,
        'correctedScore': ?correctedScore,
      });
    } on FirebaseFunctionsException catch (error) {
      throw StateError(error.message ?? 'Could not resolve the dispute.');
    }
  }

  DateTime? _date(Object? value) => value is Timestamp
      ? value.toDate()
      : value is String
      ? DateTime.tryParse(value)
      : null;
}
