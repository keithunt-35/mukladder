import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_brand.dart';
import '../../../app/platform/device_actions.dart';
import '../../../app/presentation/access_screens.dart';
import '../../../app/presentation/date_labels.dart';
import '../../../app/presentation/empty_state.dart';
import '../../../app/presentation/match_date_picker.dart';
import '../../../app/presentation/status_labels.dart';
import '../../../app/presentation/ui_kit.dart';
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
import '../domain/ranking_search.dart';
import '../domain/standings_share_text.dart';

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

    Future<void> refresh() async {
      ref
        ..invalidate(rankingProvider)
        ..invalidate(challengesProvider)
        ..invalidate(resultsProvider);
      try {
        await ref
            .read(rankingProvider.future)
            .timeout(const Duration(seconds: 10));
      } catch (_) {
        // The error state below already explains what went wrong.
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const AppBrandLockup(compact: true),
        actions: [
          if (ranking?.asData?.value case final entries?
              when entries.isNotEmpty)
            IconButton(
              tooltip: 'Share standings',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => ref
                  .read(deviceActionsProvider)
                  .shareText(
                    standingsShareText(entries, now: DateTime.now()),
                    subject: 'MUK Tennis Ladder standings',
                  ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.xs,
            AppSpacing.page,
            AppSpacing.xxl,
          ),
          children: [
            if (isPendingPlayer) ...[
              const ScreenTitle(
                title: 'Player dashboard',
                subtitle: 'Finish joining to take your place on the ladder.',
              ),
              MembershipCard(user: user),
              const SizedBox(height: AppSpacing.section),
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
              cooldownStartedAt: cooldownStartedAt,
            ),
            const SizedBox(height: AppSpacing.section),
            if (isPendingPlayer) ...[
              const Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: ListTile(
                    leading: IconTile(
                      icon: Icons.lock_outline_rounded,
                      tone: StatusTone.neutral,
                    ),
                    title: Text('Member standings are for approved players'),
                    subtitle: Text(
                      'The member list and ladder standings will be available '
                      'after an Admin approves your registration.',
                    ),
                  ),
                ),
              ),
            ] else ...[
              SectionHeader(
                title: 'Current standings',
                subtitle: ranking!.maybeWhen(
                  data: (entries) => entries.isEmpty
                      ? null
                      : '${entries.length} players · tap a name to see '
                            'their profile',
                  orElse: () => null,
                ),
              ),
              ranking.when(
                loading: () => const _RankingSkeleton(),
                error: (error, stackTrace) => _RankingError(
                  onRetry: () => ref.invalidate(rankingProvider),
                ),
                data: (entries) => entries.isEmpty
                    ? const _EmptyRanking()
                    : _SearchableRanking(
                        entries: entries,
                        currentUserId: user.id,
                        cooldownStartedAt: cooldownStartedAt,
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SearchableRanking extends StatefulWidget {
  const _SearchableRanking({
    required this.entries,
    required this.currentUserId,
    required this.cooldownStartedAt,
  });

  final List<RankingEntry> entries;
  final String currentUserId;
  final DateTime? cooldownStartedAt;

  @override
  State<_SearchableRanking> createState() => _SearchableRankingState();
}

class _SearchableRankingState extends State<_SearchableRanking> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = filterRankingEntries(widget.entries, _query);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: 'Search players',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: Theme.of(context).colorScheme.surfaceContainerLowest,
            enabledBorder: OutlineInputBorder(
              borderRadius: AppRadii.controlRadius,
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (shown.isEmpty)
          Card(
            child: ListTile(
              leading: const IconTile(
                icon: Icons.search_off_rounded,
                tone: StatusTone.neutral,
                size: 36,
              ),
              title: Text('No players match "${_query.trim()}"'),
              subtitle: const Text('Check the spelling or try a first name.'),
            ),
          )
        else
          _RankingList(
            entries: shown,
            allEntries: widget.entries,
            currentUserId: widget.currentUserId,
            cooldownStartedAt: widget.cooldownStartedAt,
          ),
      ],
    );
  }
}

class _RankingList extends StatelessWidget {
  const _RankingList({
    required this.entries,
    required this.allEntries,
    required this.currentUserId,
    required this.cooldownStartedAt,
  });

  /// Rows to show (possibly filtered by search).
  final List<RankingEntry> entries;

  /// The whole ladder, used for the viewer's own position.
  final List<RankingEntry> allEntries;
  final String currentUserId;
  final DateTime? cooldownStartedAt;

  @override
  Widget build(BuildContext context) {
    final currentPosition = _positionOf(allEntries, currentUserId);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < entries.length; index++) ...[
            if (index > 0) const Divider(indent: 72),
            _RankingRow(
              entry: entries[index],
              isCurrentPlayer: entries[index].player.id == currentUserId,
              currentPosition: currentPosition,
              onChallenge: () => _chooseChallengeType(
                context,
                entries[index],
                currentPosition!,
              ),
              onOpen: () =>
                  context.push('/players/${entries[index].player.id}'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _chooseChallengeType(
    BuildContext context,
    RankingEntry entry,
    int currentPosition,
  ) async {
    final normalAllowed = _canNormalChallenge(currentPosition, entry.position);
    final choice = await showModalBottomSheet<ChallengeType>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                0,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              child: Row(
                children: [
                  PlayerAvatar(
                    displayName: entry.player.displayName,
                    photoUrl: entry.player.photoUrl,
                    radius: 24,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Challenge ${entry.player.displayName}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          'Currently #${entry.position} · choose a challenge '
                          'type',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              enabled: normalAllowed,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
              ),
              leading: IconTile(
                icon: Icons.sports_tennis_rounded,
                tone: normalAllowed ? StatusTone.success : StatusTone.neutral,
              ),
              title: const Text('Normal challenge'),
              subtitle: Text(
                normalAllowed
                    ? 'Win to take their position.'
                    : 'Only for players up to four places above you.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(context, ChallengeType.normal),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
              ),
              leading: const IconTile(
                icon: Icons.handshake_outlined,
                tone: StatusTone.info,
              ),
              title: const Text('G.O.D. challenge'),
              subtitle: const Text('Needs their agreement to play.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(context, ChallengeType.god),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) {
      return;
    }
    if (choice == ChallengeType.normal) {
      await _showChallengeDialog(
        context,
        entry,
        currentUserId,
        currentPosition,
        cooldownStartedAt,
      );
    } else {
      await _createGodChallenge(context, entry, currentUserId);
    }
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

/// Normal challenges may target players one to four places above.
bool _canNormalChallenge(int challengerPosition, int targetPosition) {
  final gap = challengerPosition - targetPosition;
  return gap >= 1 && gap <= 4;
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
    required this.cooldownStartedAt,
  });

  final String displayName;
  final int? playerPosition;
  final int? playerCount;
  final DateTime? cooldownStartedAt;

  (IconData, String)? _status(DateTime now) {
    final cooldownEnds = cooldownStartedAt?.add(const Duration(days: 2));
    if (cooldownEnds != null && cooldownEnds.isAfter(now)) {
      return (
        Icons.timer_outlined,
        'Challenge cooldown ends ${friendlyDateTime(cooldownEnds, now: now)}',
      );
    }
    final position = playerPosition;
    if (position == null) {
      return null;
    }
    if (position == 1) {
      return (Icons.emoji_events_rounded, 'You are at the top of the ladder.');
    }
    final highest = position - 4 < 1 ? 1 : position - 4;
    return (
      Icons.bolt_rounded,
      highest == position - 1
          ? 'You can challenge #$highest.'
          : 'You can challenge #$highest to #${position - 1}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = _status(DateTime.now());
    final onHero = Colors.white.withValues(alpha: 0.78);
    return BrandHero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppBrandMark(size: 32),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'MAKERERE UNIVERSITY',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: onHero,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Welcome back,',
            style: theme.textTheme.bodyLarge?.copyWith(color: onHero),
          ),
          Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Colors.white,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _HeroStat(
                  label: 'YOUR RANK',
                  value: playerPosition == null ? '—' : '#$playerPosition',
                  large: true,
                ),
              ),
              Container(
                width: 1,
                height: 44,
                color: Colors.white.withValues(alpha: 0.2),
              ),
              const SizedBox(width: AppSpacing.xl),
              Expanded(
                child: _HeroStat(
                  label: 'PLAYERS',
                  value: playerCount?.toString() ?? '—',
                ),
              ),
            ],
          ),
          if (status != null) ...[
            const SizedBox(height: AppSpacing.xl),
            HeroChip(icon: status.$1, label: status.$2),
          ],
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    this.large = false,
  });

  final String label;
  final String value;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.72),
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style:
                (large
                        ? theme.textTheme.displaySmall
                        : theme.textTheme.headlineMedium)
                    ?.copyWith(
                      color: large ? AppColors.accent : Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
          ),
        ],
      ),
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.entry,
    required this.isCurrentPlayer,
    required this.currentPosition,
    required this.onChallenge,
    required this.onOpen,
  });

  final RankingEntry entry;
  final bool isCurrentPlayer;
  final int? currentPosition;
  final VoidCallback onChallenge;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final player = entry.player;
    final activity = player.lastActivityAt == null
        ? 'No recorded activity'
        : 'Active ${friendlyAgo(player.lastActivityAt!).toLowerCase()}';
    final position = currentPosition;
    final canChallenge = !isCurrentPlayer && position != null;
    final eligible =
        canChallenge && _canNormalChallenge(position, entry.position);

    return Material(
      color: isCurrentPlayer
          ? colors.primaryContainer.withValues(alpha: 0.4)
          : Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(
            border: isCurrentPlayer
                ? Border(left: BorderSide(color: colors.primary, width: 4))
                : null,
          ),
          padding: EdgeInsets.fromLTRB(
            isCurrentPlayer ? AppSpacing.md : AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              _RankBadge(position: entry.position),
              const SizedBox(width: AppSpacing.md),
              PlayerAvatar(
                displayName: player.displayName,
                photoUrl: player.photoUrl,
                radius: 20,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            player.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isCurrentPlayer) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xxs,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: AppRadii.pillRadius,
                            ),
                            child: Text(
                              'You',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        _MovementIndicator(movement: entry.recentMovement()),
                        Flexible(
                          child: Text(
                            activity,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (eligible)
                Tooltip(
                  message: 'Challenge ${player.displayName}',
                  child: FilledButton.tonal(
                    onPressed: onChallenge,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 40),
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.onPrimaryContainer,
                      textStyle: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                    ),
                    child: const Text('Challenge'),
                  ),
                )
              else if (canChallenge)
                IconButton(
                  tooltip: 'Challenge ${player.displayName}',
                  onPressed: onChallenge,
                  color: colors.onSurfaceVariant,
                  icon: const Icon(Icons.more_horiz_rounded),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MovementIndicator extends StatelessWidget {
  const _MovementIndicator({required this.movement});

  final int movement;

  @override
  Widget build(BuildContext context) {
    if (movement == 0) {
      return const SizedBox.shrink();
    }
    final up = movement > 0;
    final places = movement.abs();
    final (background, foreground) = toneColors(
      context,
      up ? StatusTone.success : StatusTone.danger,
    );
    return Semantics(
      label:
          '${up ? 'Up' : 'Down'} $places '
          '${places == 1 ? 'place' : 'places'} this week',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(right: AppSpacing.sm),
        padding: const EdgeInsets.only(right: AppSpacing.xs + AppSpacing.xxs),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppRadii.pillRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              up ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
              size: 18,
              color: foreground,
            ),
            Text(
              '$places',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: foreground, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.position});

  final int position;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final medal = switch (position) {
      1 => AppColors.gold,
      2 => AppColors.silver,
      3 => AppColors.bronze,
      _ => null,
    };
    final text = Text(
      '$position',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w800,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: medal == null ? colors.onSurfaceVariant : Colors.black87,
      ),
    );
    return Semantics(
      label: 'Position $position',
      excludeSemantics: true,
      child: SizedBox(
        width: 32,
        height: 32,
        child: medal == null
            ? Center(child: text)
            : DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color.lerp(medal, Colors.white, 0.35)!, medal],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: medal.withValues(alpha: 0.45),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Center(child: text),
              ),
      ),
    );
  }
}

class _RankingSkeleton extends StatelessWidget {
  const _RankingSkeleton();

  @override
  Widget build(BuildContext context) {
    final shade = Theme.of(context).colorScheme.surfaceContainerHigh;
    return Semantics(
      label: 'Loading standings',
      child: Card(
        child: Column(
          children: [
            for (var index = 0; index < 6; index++) ...[
              if (index > 0) const Divider(indent: 72),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    CircleAvatar(radius: 14, backgroundColor: shade),
                    const SizedBox(width: AppSpacing.md),
                    CircleAvatar(radius: 20, backgroundColor: shade),
                    const SizedBox(width: AppSpacing.md),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBar(width: 120.0 + (index % 3) * 24),
                        const SizedBox(height: AppSpacing.sm),
                        const SkeletonBar(width: 80, height: 10),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyRanking extends StatelessWidget {
  const _EmptyRanking();

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.emoji_events_outlined,
      title: 'No ranking data yet',
      message: 'Players will appear here once the ladder is set up.',
    );
  }
}

class _RankingError extends StatelessWidget {
  const _RankingError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_outlined,
      title: 'Unable to load ranking',
      message: 'Check your connection and try again.',
      actionLabel: 'Retry',
      onAction: onRetry,
    );
  }
}
