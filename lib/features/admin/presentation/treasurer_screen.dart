import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/presentation/empty_state.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/access_screens.dart';
import '../../../app/presentation/status_chip.dart';
import '../../../app/presentation/status_labels.dart';
import '../../../app/presentation/ui_kit.dart';
import '../../../app/theme/app_tokens.dart';
import '../../players/domain/player.dart';
import '../../players/presentation/player_avatar.dart';
import 'admin_summary_card.dart';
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
        actions: [
          const ExportMenuButton(kinds: [ExportKind.standings]),
          IconButton(
            tooltip: 'Your account',
            onPressed: () => context.go('/profile'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
          const SizedBox(width: AppSpacing.xs),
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
        data: (entries) {
          int count(PaymentStatus status) => entries
              .where((entry) => entry.player.paymentStatus == status)
              .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.xs,
              AppSpacing.page,
              AppSpacing.xxl,
            ),
            children: [
              const ScreenTitle(
                title: 'Payment-status overview',
                subtitle:
                    'Payment status is a flag only. Payment credentials and '
                    'processing are not stored in MUKLadder.',
              ),
              AdminStatGrid(
                stats: [
                  AdminStat(
                    title: 'Paid',
                    value: '${count(PaymentStatus.paid)}',
                    caption: 'of ${entries.length} members',
                    icon: Icons.verified_outlined,
                  ),
                  AdminStat(
                    title: 'Pending',
                    value: '${count(PaymentStatus.pending)}',
                    caption: 'Waiting for verification',
                    icon: Icons.hourglass_top_rounded,
                    needsAttention: count(PaymentStatus.pending) > 0,
                  ),
                  AdminStat(
                    title: 'Overdue',
                    value: '${count(PaymentStatus.overdue)}',
                    caption: 'Follow up with the player',
                    icon: Icons.error_outline_rounded,
                    needsAttention: count(PaymentStatus.overdue) > 0,
                  ),
                  AdminStat(
                    title: 'Unknown',
                    value: '${count(PaymentStatus.unknown)}',
                    caption: 'No status recorded',
                    icon: Icons.help_outline_rounded,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.section),
              const SectionHeader(title: 'Members'),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0) const Divider(indent: 72),
                      ListTile(
                        leading: PlayerAvatar(
                          displayName: entries[i].player.displayName,
                          photoUrl: entries[i].player.photoUrl,
                          radius: 20,
                        ),
                        title: Text(entries[i].player.displayName),
                        subtitle: Text('Position ${entries[i].position}'),
                        trailing: StatusChip(
                          paymentStatusLabel(entries[i].player.paymentStatus),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
