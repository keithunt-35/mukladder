import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/access_screens.dart';
import '../../../app/presentation/date_labels.dart';
import '../../../app/presentation/match_date_picker.dart';
import '../../../app/theme/app_tokens.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../challenges/application/challenge_providers.dart';
import '../../challenges/domain/challenge.dart';
import '../../membership/presentation/membership_card.dart';
import '../../players/presentation/player_avatar.dart';
import '../../results/application/result_providers.dart';
import '../../results/domain/match_result.dart';
import '../application/ranking_providers.dart';
import '../domain/ranking_entry.dart';

class LadderScreen extends ConsumerWidget {
  const LadderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const AuthenticationRequiredScreen();
    }
    final isPendingPlayer =
        user.role == AppRole.player && !user.registrationApproved;
    final ranking = isPendingPlayer ? null : ref.watch(rankingProvider);
    final challenges = isPendingPlayer
        ? const <Challenge>[]
        : ref
              .watch(challengesProvider)
              .maybeWhen(data: (items) => items, orElse: () => const []);
    final results = isPendingPlayer
        ? const <MatchResult>[]
        : ref
              .watch(resultsProvider)
              .maybeWhen(data: (items) => items, orElse: () => const []);
    DateTime? cooldownStartedAt = ranking?.maybeWhen(
      data: (entries) {
        for (final entry in entries) {
          if (entry.player.id == user.id) {
            return entry.player.cooldownStartedAt;
          }
        }
        return null;
      },
      orElse: () => null,
    );
    // Fallback for older results that pre-date server cooldown stamps.
    if (cooldownStartedAt == null) {
      for (final result in results) {
        if (result.status != ResultStatus.confirmed) {
          continue;
        }
        final matchingChallenges = challenges.where(
          (item) => item.id == result.challengeId,
        );
        final challenge = matchingChallenges.isEmpty
            ? null
            : matchingChallenges.first;
        if (challenge?.challengerId != user.id) {
          continue;
        }
        if (cooldownStartedAt == null ||
            result.submittedAt.isAfter(cooldownStartedAt)) {
          cooldownStartedAt = result.submittedAt;
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: const AppBrandLockup(compact: true)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (isPendingPlayer) ...[
            Text(
              'Player dashboard',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            MembershipCard(user: user),
            const SizedBox(height: 16),
          ],
          _LadderHero(
            displayName: user.displayName,
            playerPosition: ranking?.maybeWhen(
              data: (entries) => _positionOf(entries, user.id),
              orElse: () => null,
            ),
            playerCount: ranking?.maybeWhen(
              data: (entries) => entries.length,
              orElse: () => null,
            ),
          ),
          const SizedBox(height: 24),
          if (isPendingPlayer) ...[
            const Card(
              child: ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Member standings are for approved players'),
                subtitle: Text(
                  'The member list and ladder standings will be available '
                  'after an Admin approves your registration.',
                ),
              ),
            ),
          ] else ...[
            Text(
              'Current standings',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Standings follow the ranking feed configured for this tournament.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            ranking!.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (error, stackTrace) =>
                  _RankingError(onRetry: () => ref.invalidate(rankingProvider)),
              data: (entries) => entries.isEmpty
                  ? const _EmptyRanking()
                  : _RankingList(
                      entries: entries,
                      currentUserId: user.id,
                      cooldownStartedAt: cooldownStartedAt,
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RankingList extends StatelessWidget {
  const _RankingList({
    required this.entries,
    required this.currentUserId,
    required this.cooldownStartedAt,
  });

  final List<RankingEntry> entries;
  final String currentUserId;
  final DateTime? cooldownStartedAt;

  @override
  Widget build(BuildContext context) {
    final currentPosition = _positionOf(entries, currentUserId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...entries.map((entry) {
          final isCurrentPlayer = entry.player.id == currentUserId;
          final canChallenge = !isCurrentPlayer && currentPosition != null;
          return Card(
            color: isCurrentPlayer
                ? Theme.of(context).colorScheme.primaryContainer
                : null,
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              leading: SizedBox(
                width: 84,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _RankBadge(position: entry.position),
                    const SizedBox(width: 4),
                    PlayerAvatar(
                      displayName: entry.player.displayName,
                      photoUrl: entry.player.photoUrl,
                      radius: 19,
                    ),
                  ],
                ),
              ),
              title: Text(
                entry.player.displayName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                entry.player.lastActivityAt == null
                    ? 'No recorded activity'
                    : 'Active ${friendlyAgo(entry.player.lastActivityAt!).toLowerCase()}',
              ),
              trailing: canChallenge
                  ? PopupMenuButton<String>(
                      tooltip: 'Challenge ${entry.player.displayName}',
                      icon: const Icon(Icons.more_vert),
                      onSelected: (action) {
                        if (action == 'normal') {
                          _showChallengeDialog(
                            context,
                            entry,
                            currentUserId,
                            currentPosition,
                            cooldownStartedAt,
                          );
                        } else {
                          _createGodChallenge(context, entry, currentUserId);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'normal',
                          child: Text('Normal challenge'),
                        ),
                        PopupMenuItem(
                          value: 'god',
                          child: Text('G.O.D. challenge'),
                        ),
                      ],
                    )
                  : Text(
                      isCurrentPlayer ? 'You' : 'Join the ladder to challenge',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _createGodChallenge(
    BuildContext context,
    RankingEntry entry,
    String currentUserId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create G.O.D. challenge?'),
        content: Text(
          'Send a G.O.D. challenge to ${entry.player.displayName}? '
          'The challenge will require their mutual consent.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send G.O.D. challenge'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final proposedDate = await chooseMatchDate(context);
    if (proposedDate == null || !context.mounted) {
      return;
    }

    try {
      final container = ProviderScope.containerOf(context);
      await container.read(
        godChallengeCreationProvider(
          GodChallengeRequest(
            challengerId: currentUserId,
            challengedId: entry.player.id,
            createdAt: DateTime.now(),
            proposedDate: proposedDate,
          ),
        ).future,
      );
      container.invalidate(challengesProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'G.O.D. challenge sent to ${entry.player.displayName}.',
            ),
          ),
        );
      }
    } on ArgumentError catch (error) {
      if (context.mounted) {
        _showChallengeError(context, error.message.toString());
      }
    } on StateError catch (error) {
      if (context.mounted) {
        _showChallengeError(context, error.message);
      }
    }
  }

  Future<void> _showChallengeDialog(
    BuildContext context,
    RankingEntry entry,
    String currentUserId,
    int currentUserPosition,
    DateTime? cooldownStartedAt,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create Normal challenge?'),
        content: Text(
          'Send a challenge to ${entry.player.displayName}? '
          'You can follow its status from the Challenges tab.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send challenge'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final proposedDate = await chooseMatchDate(context);
    if (proposedDate == null || !context.mounted) {
      return;
    }

    final container = ProviderScope.containerOf(context);
    final createdAt = DateTime.now();
    final request = ChallengeRequest(
      challengerId: currentUserId,
      challengedId: entry.player.id,
      createdAt: createdAt,
      challengerPosition: currentUserPosition,
      challengedPosition: entry.position,
      proposedDate: proposedDate,
      cooldownStartedAt: cooldownStartedAt,
    );
    try {
      await container.read(challengeCreationProvider(request).future);
      container.invalidate(challengesProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Challenge sent to ${entry.player.displayName}'),
          ),
        );
      }
    } on ArgumentError catch (error) {
      if (context.mounted) {
        _showChallengeError(context, error.message.toString());
      }
    } on StateError catch (error) {
      if (context.mounted) {
        _showChallengeError(context, error.message);
      }
    }
  }

  void _showChallengeError(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

int? _positionOf(List<RankingEntry> entries, String playerId) {
  for (final entry in entries) {
    if (entry.player.id == playerId) {
      return entry.position;
    }
  }
  return null;
}

class _LadderHero extends StatelessWidget {
  const _LadderHero({
    required this.displayName,
    required this.playerPosition,
    required this.playerCount,
  });

  final String displayName;
  final int? playerPosition;
  final int? playerCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: AppRadii.heroRadius,
        gradient: const LinearGradient(
          colors: [AppColors.brand, AppColors.brandDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.brand.withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppBrandMark(size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'MAKERERE UNIVERSITY',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const Icon(Icons.sports_tennis, color: AppColors.accent),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Welcome back,',
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
          ),
          Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _HeroStat(
                label: 'YOUR RANK',
                value: playerPosition == null ? '—' : '#$playerPosition',
              ),
              const SizedBox(width: 28),
              _HeroStat(
                label: 'PLAYERS',
                value: playerCount?.toString() ?? '—',
              ),
              const Spacer(),
              Icon(Icons.trending_up, color: colors.tertiary),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.85),
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.position});

  final int position;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final highlighted = position <= 3;
    return CircleAvatar(
      radius: 19,
      backgroundColor: highlighted
          ? colors.tertiaryContainer
          : colors.surfaceContainerHighest,
      foregroundColor: highlighted
          ? colors.onTertiaryContainer
          : colors.onSurfaceVariant,
      child: Text(
        '$position',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _EmptyRanking extends StatelessWidget {
  const _EmptyRanking();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: ListTile(
        leading: Icon(Icons.people_outline),
        title: Text('No ranking data yet'),
        subtitle: Text(
          'Players will appear here when the ladder is populated.',
        ),
      ),
    );
  }
}

class _RankingError extends StatelessWidget {
  const _RankingError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.error_outline),
        title: const Text('Unable to load ranking'),
        subtitle: const Text('Please try again.'),
        trailing: TextButton(onPressed: onRetry, child: const Text('Retry')),
      ),
    );
  }
}
