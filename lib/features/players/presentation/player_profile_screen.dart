import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/presentation/access_screens.dart';
import '../../../app/presentation/date_labels.dart';
import '../../../app/presentation/empty_state.dart';
import '../../../app/theme/app_tokens.dart';
import '../../auth/application/auth_providers.dart';
import '../../ladder/application/ranking_providers.dart';
import '../../ladder/domain/ranking_entry.dart';
import '../../results/application/result_providers.dart';
import '../../results/domain/match_result.dart';
import '../../results/domain/player_stats.dart';
import 'player_avatar.dart';
import 'player_insights.dart';

/// Another member's ladder profile: position, movement, ranking history and
/// the viewer's head-to-head record against them.
///
/// Players can only read results of their own matches, so this shows the
/// viewer's record against the player, not the player's full record.
class PlayerProfileScreen extends ConsumerWidget {
  const PlayerProfileScreen({required this.playerId, super.key});

  final String playerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewer = ref.watch(currentUserProvider);
    if (viewer == null) {
      return const AuthenticationRequiredScreen();
    }
    final ranking = ref.watch(rankingProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Player')),
      body: ranking.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Unable to load this player',
          message: 'Check your connection and try again.',
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(rankingProvider),
        ),
        data: (entries) {
          RankingEntry? entry;
          for (final item in entries) {
            if (item.player.id == playerId) entry = item;
          }
          if (entry == null) {
            return const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Player not on the ladder',
              message: 'This player is no longer in the current standings.',
            );
          }
          return _PlayerProfileBody(
            entry: entry,
            isViewer: viewer.id == playerId,
            viewerId: viewer.id,
          );
        },
      ),
    );
  }
}

class _PlayerProfileBody extends ConsumerWidget {
  const _PlayerProfileBody({
    required this.entry,
    required this.isViewer,
    required this.viewerId,
  });

  final RankingEntry entry;
  final bool isViewer;
  final String viewerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final player = entry.player;
    final movement = entry.recentMovement();
    final movementText = movement > 0
        ? 'Up $movement this week'
        : movement < 0
        ? 'Down ${-movement} this week'
        : 'No change this week';
    final activity = player.lastActivityAt == null
        ? 'No recorded activity'
        : 'Active ${friendlyAgo(player.lastActivityAt!).toLowerCase()}';

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        Center(
          child: PlayerAvatar(
            displayName: player.displayName,
            photoUrl: player.photoUrl,
            radius: 44,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          player.displayName,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '#${entry.position} · $movementText · $activity',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (isViewer) ...[
          const SizedBox(height: AppSpacing.md),
          Center(
            child: FilledButton.tonal(
              onPressed: () => context.go('/profile'),
              child: const Text('This is you — open your profile'),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        RankingHistoryCard(userId: player.id),
        if (!isViewer) ...[
          const SizedBox(height: AppSpacing.xl),
          _HeadToHeadSection(viewerId: viewerId, opponentId: player.id),
        ],
      ],
    );
  }
}

class _HeadToHeadSection extends ConsumerWidget {
  const _HeadToHeadSection({required this.viewerId, required this.opponentId});

  final String viewerId;
  final String opponentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history = ref.watch(playerMatchHistoryProvider(viewerId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('You vs this player', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        history.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (_, _) => const Card(
            child: ListTile(
              leading: Icon(Icons.error_outline),
              title: Text('Unable to load your matches'),
            ),
          ),
          data: (entries) {
            final matches = entries
                .where((entry) => entry.opponentId == opponentId)
                .toList(growable: false);
            if (matches.isEmpty) {
              return const Card(
                child: ListTile(
                  leading: Icon(Icons.sports_tennis_outlined),
                  title: Text('You have not played each other yet'),
                ),
              );
            }
            final stats = PlayerStats.fromHistory(matches);
            return Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stats.played == 0
                          ? 'No confirmed results yet'
                          : 'You won ${stats.wins}, lost ${stats.losses}',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final match in matches.take(5))
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${friendlyDay(match.playedAt)} · '
                                '${match.score}',
                              ),
                            ),
                            Text(switch ((match.status, match.viewerWon)) {
                              (ResultStatus.confirmed, true) => 'Won',
                              (ResultStatus.confirmed, false) => 'Lost',
                              _ => match.statusLabel,
                            }, style: theme.textTheme.labelLarge),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
