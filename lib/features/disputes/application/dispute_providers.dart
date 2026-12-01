import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/dispute_repository.dart';
import '../domain/disputed_result.dart';

final disputeRepositoryProvider = Provider<DisputeRepository>((ref) {
  if (defaultTargetPlatform != TargetPlatform.android) {
    return const EmptyDisputeRepository();
  }
  return FirebaseDisputeRepository();
});

final disputedResultsProvider = StreamProvider<List<DisputedResult>>((ref) {
  return ref.watch(disputeRepositoryProvider).watchDisputes();
});
