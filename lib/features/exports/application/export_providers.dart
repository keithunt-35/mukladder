import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/admin_export_repository.dart';

final adminExportRepositoryProvider = Provider<AdminExportRepository>((ref) {
  if (defaultTargetPlatform != TargetPlatform.android) {
    return const EmptyAdminExportRepository();
  }
  return FirestoreAdminExportRepository();
});
