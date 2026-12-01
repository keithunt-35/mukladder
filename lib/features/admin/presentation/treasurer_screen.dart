import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/presentation/empty_state.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/access_screens.dart';
import '../../../app/presentation/status_chip.dart';
import '../../../app/presentation/status_labels.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../exports/presentation/export_menu.dart';
import '../../ladder/application/ranking_providers.dart';

class TreasurerScreen extends ConsumerWidget {
  const TreasurerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const AuthenticationRequiredScreen();
    }
    if (user.role != AppRole.treasurer) {
      return const RoleDeniedScreen(requiredRole: AppRole.treasurer);
    }

    final ranking = ref.watch(rankingProvider);
    return Scaffold(
      appBar: AppBar(
        title: const AppBrandLockup(compact: true),
        actions: const [
          ExportMenuButton(kinds: [ExportKind.standings]),
        ],
      ),
      body: ranking.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load payment overview',
            message: 'Check your connection and try again.',
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(rankingProvider),
          ),
        ),
        data: (entries) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Semantics(
              header: true,
              child: Text(
                'Payment-status overview',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Payment status is a flag only. Payment credentials and '
              'processing are not stored in MUKLadder.',
            ),
            const SizedBox(height: 16),
            ...entries.map(
              (entry) => ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(entry.player.displayName),
                subtitle: Text('Position ${entry.position}'),
                trailing: StatusChip(
                  paymentStatusLabel(entry.player.paymentStatus),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
