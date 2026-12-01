import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/ranking_history_point.dart';

abstract interface class RankingHistoryRepository {
  Future<List<RankingHistoryPoint>> getHistory(String playerId);
}

class EmptyRankingHistoryRepository implements RankingHistoryRepository {
  const EmptyRankingHistoryRepository();

  @override
  Future<List<RankingHistoryPoint>> getHistory(String playerId) async =>
      const [];
}

/// Reads `players/{playerId}/rankingHistory`, written only by Cloud
/// Functions when a ranking changes.
class FirestoreRankingHistoryRepository implements RankingHistoryRepository {
  FirestoreRankingHistoryRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<List<RankingHistoryPoint>> getHistory(String playerId) async {
    final snapshot = await _firestore
        .collection('players')
        .doc(playerId)
        .collection('rankingHistory')
        .orderBy('effectiveAt', descending: true)
        .limit(60)
        .get();
    final points = <RankingHistoryPoint>[];
    for (final document in snapshot.docs) {
      final data = document.data();
      final position = data['position'];
      final at = data['effectiveAt'];
      if (position is! int || position < 1 || at is! Timestamp) {
        continue;
      }
      points.add(
        RankingHistoryPoint(
          position: position,
          previousPosition: data['previousPosition'] as int?,
          reason: RankingHistoryPoint.reasonFrom(data['reason']),
          at: at.toDate(),
        ),
      );
    }
    return points.reversed.toList(growable: false);
  }
}
