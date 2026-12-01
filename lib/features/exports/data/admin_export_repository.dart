import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/csv_export.dart';

/// Reads what the Admin export needs. Only Admins can read `users`, so the
/// members and matches exports are Admin-only.
abstract interface class AdminExportRepository {
  Future<List<MemberExportRow>> members();
  Future<List<MatchExportRow>> matches();
}

class EmptyAdminExportRepository implements AdminExportRepository {
  const EmptyAdminExportRepository();

  @override
  Future<List<MemberExportRow>> members() async => const [];

  @override
  Future<List<MatchExportRow>> matches() async => const [];
}

class FirestoreAdminExportRepository implements AdminExportRepository {
  FirestoreAdminExportRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<List<MemberExportRow>> members() async {
    final [users, players, rankings] = await Future.wait([
      _firestore.collection('users').get(),
      _firestore.collection('players').get(),
      _firestore.collection('rankings').get(),
    ]);
    final playerById = {for (final d in players.docs) d.id: d.data()};
    final positionById = <String, int>{};
    for (final d in rankings.docs) {
      final data = d.data();
      final id = data['playerId'] as String? ?? d.id;
      if (data['position'] case final int position) positionById[id] = position;
    }
    return [
      for (final d in users.docs)
        MemberExportRow(
          name: d.data()['displayName'] as String? ?? 'Unnamed',
          email: d.data()['email'] as String? ?? '',
          role: d.data()['role'] as String? ?? 'player',
          registrationStatus:
              d.data()['registrationStatus'] as String? ?? 'unknown',
          joinRequestStatus:
              (playerById[d.id]?['joinRequestStatus'] ??
                      d.data()['joinRequestStatus'])
                  as String? ??
              'notRequested',
          paymentStatus:
              (playerById[d.id]?['paymentStatus'] ?? d.data()['paymentStatus'])
                  as String? ??
              'unknown',
          paymentReference:
              (playerById[d.id]?['paymentReference'] ??
                      d.data()['paymentReference'])
                  as String?,
          position: positionById[d.id],
        ),
    ];
  }

  @override
  Future<List<MatchExportRow>> matches() async {
    final [challenges, results, players] = await Future.wait([
      _firestore.collection('challenges').get(),
      _firestore.collection('results').get(),
      _firestore.collection('players').get(),
    ]);
    final names = <String, String>{};
    for (final d in players.docs) {
      final name = d.data()['displayName'] as String?;
      if (name == null) continue;
      names[d.id] = name;
      if (d.data()['userId'] case final String userId) names[userId] = name;
    }
    final resultByChallenge = {
      for (final d in results.docs)
        if (d.data()['challengeId'] case final String id) id: d.data(),
    };
    String name(Object? id) => names[id] ?? (id as String? ?? '');
    return [
      for (final d in challenges.docs)
        if (_date(d.data()['createdAt']) case final createdAt?)
          MatchExportRow(
            createdAt: createdAt,
            matchDate: _date(d.data()['proposedDate']),
            challenger: name(d.data()['challengerId']),
            challenged: name(d.data()['challengedId']),
            type: d.data()['type'] == 'god' ? 'G.O.D.' : 'Normal',
            status: d.data()['status'] as String? ?? '',
            score: resultByChallenge[d.id]?['score'] as String?,
            resultStatus: resultByChallenge[d.id]?['status'] as String?,
            winner: resultByChallenge[d.id]?['winnerId'] == null
                ? null
                : name(resultByChallenge[d.id]!['winnerId']),
          ),
    ];
  }

  DateTime? _date(Object? value) => value is Timestamp
      ? value.toDate()
      : value is String
      ? DateTime.tryParse(value)
      : null;
}
