import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../challenges/data/challenge_repository.dart';
import '../../challenges/domain/challenge.dart';
import '../../challenges/domain/challenge_rules.dart';
import '../domain/match_result.dart';
import '../domain/match_score.dart';
import 'result_repository.dart';

class FirestoreResultRepository implements ResultRepository {
  FirestoreResultRepository({
    required this.challengeRepository,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance;

  final ChallengeRepository challengeRepository;
  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  @override
  Future<List<MatchResult>> getResults() async {
    final challenges = await challengeRepository.getChallenges();
    final snapshots = await Future.wait(
      challenges.map(
        (challenge) => _firestore
            .collection('results')
            .where('challengeId', isEqualTo: challenge.id)
            .get(),
      ),
    );
    final documents = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final snapshot in snapshots) {
      for (final document in snapshot.docs) {
        documents[document.id] = document;
      }
    }
    return documents.values.map(_fromDocument).toList(growable: false);
  }

  @override
  Future<MatchResult> submitResult({
    required String challengeId,
    required String submittedBy,
    required String score,
    required DateTime submittedAt,
  }) async {
    final signedInUserId = FirebaseAuth.instance.currentUser?.uid;
    if (signedInUserId == null || signedInUserId != submittedBy) {
      throw StateError('The signed-in user must submit this result.');
    }
    final challenge = await challengeRepository.getChallenge(challengeId);
    if (challenge.status != ChallengeStatus.accepted) {
      throw StateError(
        'Results can only be submitted for accepted challenges.',
      );
    }
    if (challenge.challengerId != submittedBy &&
        challenge.challengedId != submittedBy) {
      throw StateError('Only a challenge participant can submit a result.');
    }
    if (!MatchScore.isValid(score)) {
      throw const FormatException(
        'Use scores such as 6-4, 6-3 with one or more sets.',
      );
    }
    if (challenge.proposedDate != null) {
      ChallengeRules.validateResultSubmission(
        matchDate: challenge.proposedDate!,
        submittedAt: submittedAt,
      );
    }
    // Submission goes through the trusted Cloud Function so the 8 p.m.
    // deadline is checked with server time and the opponent is notified.
    final Object? data;
    try {
      final response = await _functions
          .httpsCallable('submitMatchResult')
          .call<Object?>({'challengeId': challengeId, 'score': score.trim()});
      data = response.data;
    } on FirebaseFunctionsException catch (error) {
      throw StateError(error.message ?? 'Unable to submit this result.');
    }
    final resultId = data is Map ? data['resultId'] : null;
    if (resultId is! String || resultId.isEmpty) {
      throw StateError('Unable to submit this result.');
    }
    return _get(resultId);
  }

  @override
  Future<MatchResult> transitionResult({
    required String resultId,
    required String actorId,
    required ResultStatus status,
  }) async {
    final signedInUserId = FirebaseAuth.instance.currentUser?.uid;
    if (signedInUserId == null || signedInUserId != actorId) {
      throw StateError('The signed-in user must review this result.');
    }

    // Confirmed results must go through the trusted Cloud Function so ranking,
    // cooldown and audit updates stay server-authoritative.
    if (status == ResultStatus.confirmed) {
      try {
        await _functions.httpsCallable('confirmMatchResult').call({
          'resultId': resultId,
        });
      } on FirebaseFunctionsException catch (error) {
        throw StateError(error.message ?? 'Unable to confirm this result.');
      }
      return _get(resultId);
    }

    if (status != ResultStatus.disputed) {
      throw StateError('Unsupported result transition.');
    }

    final resultReference = _firestore.collection('results').doc(resultId);
    MatchResult? updated;
    await _firestore.runTransaction((transaction) async {
      final resultSnapshot = await transaction.get(resultReference);
      final resultData = resultSnapshot.data();
      if (resultData == null) {
        throw StateError('Result was not found.');
      }
      final current = _fromData(resultId, resultData);
      final challengeReference = _firestore
          .collection('challenges')
          .doc(current.challengeId);
      final challengeSnapshot = await transaction.get(challengeReference);
      final challengeData = challengeSnapshot.data();
      if (challengeData == null) {
        throw StateError('Challenge was not found.');
      }
      if (actorId != challengeData['challengerId'] &&
          actorId != challengeData['challengedId']) {
        throw StateError('Only challenge participants can review a result.');
      }
      if (actorId == current.submittedBy) {
        throw StateError(
          'The result submitter cannot dispute their own score.',
        );
      }
      final next = current.transitionTo(status);
      transaction.update(resultReference, {
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
        'reviewedBy': actorId,
        'reviewedAt': FieldValue.serverTimestamp(),
      });
      updated = next;
    });
    return updated!;
  }

  Future<MatchResult> _get(String id) async {
    final document = await _firestore.collection('results').doc(id).get();
    final data = document.data();
    if (!document.exists || data == null) {
      throw StateError('Result was not found after it was written.');
    }
    return _fromData(document.id, data);
  }

  MatchResult _fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) => _fromData(document.id, document.data());

  MatchResult _fromData(String id, Map<String, dynamic> data) {
    final submittedAt = data['submittedAt'];
    return MatchResult(
      id: id,
      challengeId: data['challengeId'] as String,
      submittedBy: data['submittedBy'] as String,
      score: data['score'] as String,
      status: ResultStatus.values.byName(data['status'] as String),
      submittedAt: submittedAt is Timestamp
          ? submittedAt.toDate()
          : DateTime.parse(submittedAt as String),
    );
  }
}
