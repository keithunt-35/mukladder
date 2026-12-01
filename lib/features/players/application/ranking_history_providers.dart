import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/ranking_history_repository.dart';
import '../domain/ranking_history_point.dart';

final rankingHistoryRepositoryProvider = Provider<RankingHistoryRepository>((
  ref,
) {
  if (defaultTargetPlatform != TargetPlatform.android) {
    return const EmptyRankingHistoryRepository();
  }
  return FirestoreRankingHistoryRepository();
});

final rankingHistoryProvider =
    FutureProvider.family<List<RankingHistoryPoint>, String>((ref, playerId) {
      return ref.watch(rankingHistoryRepositoryProvider).getHistory(playerId);
    });
