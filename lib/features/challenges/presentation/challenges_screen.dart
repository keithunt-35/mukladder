import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_brand.dart';
import '../../../app/platform/device_actions.dart';
import '../../../app/presentation/access_screens.dart';
import '../../../app/presentation/date_labels.dart';
import '../../../app/presentation/empty_state.dart';
import '../../../app/presentation/match_date_picker.dart';
import '../../../app/presentation/status_chip.dart';
import '../../../app/presentation/status_labels.dart';
import '../../../app/presentation/ui_kit.dart';
import '../../../app/theme/app_tokens.dart';
import '../../auth/application/auth_providers.dart';
import '../../ladder/application/ranking_providers.dart';
import '../../results/application/result_providers.dart';
import '../../players/domain/player.dart';
import '../../players/presentation/player_avatar.dart';
import '../../results/domain/match_result.dart';
import '../../results/domain/match_score.dart';
import '../application/challenge_providers.dart';
import '../domain/challenge.dart';
import '../domain/match_calendar_entry.dart';
import 'challenge_sections.dart';

class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const AuthenticationRequiredScreen();
    }
    final challenges = ref.watch(challengesProvider);
    final results = ref
        .watch(resultsProvider)
        .maybeWhen(data: (items) => items, orElse: () => const <MatchResult>[]);
    final playersById = ref
        .watch(rankingProvider)
        .maybeWhen(
          data: (entries) => {
            for (final entry in entries) entry.player.id: entry.player,
          },
          orElse: () => const <String, Player>{},
        );

    Future<void> refresh() async {
      ref
        ..invalidate(challengesProvider)
        ..invalidate(resultsProvider);
      try {
        await ref
            .read(challengesProvider.future)
            .timeout(const Duration(seconds: 10));
      } catch (_) {
        // The error state explains the failure.
      }
    }

    return Scaffold(
      appBar: AppBar(title: const AppBrandLockup(compact: true)),
      body: challenges.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load challenges',
            message: 'Check your connection and try again.',
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(challengesProvider),
          ),
        ),
        data: (items) {
          final now = DateTime.now();
          final sections = <ChallengeSection, List<(Challenge, MatchResult?)>>{
            for (final section in ChallengeSection.values) section: [],
          };
          for (final challenge in items) {
            if (challenge.challengedId != user.id &&
                challenge.challengerId != user.id) {
              continue;
            }
            MatchResult? result;
            for (final item in results) {
              if (item.challengeId == challenge.id) {
                result = item;
                break;
              }
            }
            final section = challengeSectionFor(
              challenge: challenge,
              result: result,
              viewerId: user.id,
              now: now,
            );
            sections[section]!.add((challenge, result));
          }
          sections[ChallengeSection.upcoming]!.sort(
            (a, b) => (a.$1.proposedDate ?? a.$1.createdAt).compareTo(
              b.$1.proposedDate ?? b.$1.createdAt,
            ),
          );
          sections[ChallengeSection.history]!.sort(
            (a, b) => b.$1.createdAt.compareTo(a.$1.createdAt),
          );
          final isEmpty = sections.values.every((list) => list.isEmpty);

          return RefreshIndicator(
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
                const ScreenTitle(
                  title: 'Your matches',
                  subtitle:
                      'Challenges you have sent and received, with what to '
                      'do next.',
                ),
                if (!isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _ChallengeSummary(
                      actionNeeded:
                          sections[ChallengeSection.actionNeeded]!.length,
                      upcoming: sections[ChallengeSection.upcoming]!.length,
                      history: sections[ChallengeSection.history]!.length,
                    ),
                  ),
                if (isEmpty)
                  const EmptyState(
                    icon: Icons.sports_tennis,
                    title: 'No challenges yet',
                    message:
                        'Open the Ladder tab and challenge a player up to '
                        'four places above you.',
                  ),
                for (final section in ChallengeSection.values)
                  if (sections[section]!.isNotEmpty) ...[
                    _SectionHeader(
                      title: switch (section) {
                        ChallengeSection.actionNeeded => 'Needs your action',
                        ChallengeSection.upcoming => 'Upcoming',
                        ChallengeSection.history => 'History',
                      },
                      count: sections[section]!.length,
                      urgent: section == ChallengeSection.actionNeeded,
                    ),
                    for (final (challenge, result) in sections[section]!)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: _ChallengeCard(
                          challenge: challenge,
                          currentUserId: user.id,
                          result: result,
                          playersById: playersById,
                          now: now,
                          onSubmitResult: () => _submitResult(
                            context,
                            ref,
                            challenge,
                            user.id,
                            playersById,
                          ),
                          onTransitionResult: (result, status) =>
                              _transitionResult(
                                context,
                                ref,
                                result,
                                user.id,
                                status,
                              ),
                          onRespond: (response) => _respond(
                            context,
                            ref,
                            challenge,
                            user.id,
                            response,
                          ),
                          onAddToCalendar: (entry) =>
                              _addToCalendar(context, ref, entry),
                        ),
                      ),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _respond(
    BuildContext context,
    WidgetRef ref,
    Challenge challenge,
    String userId,
    ChallengeStatus response,
  ) async {
    DateTime? alternativeDate;
    if (response == ChallengeStatus.alternativeDateProposed) {
      alternativeDate = await chooseMatchDate(context);
      if (alternativeDate == null || !context.mounted) {
        return;
      }
    }
    try {
      await ref.read(
        challengeResponseProvider(
          ChallengeResponseRequest(
            challengeId: challenge.id,
            respondentId: userId,
            response: response,
            respondedAt: DateTime.now(),
            alternativeDate: alternativeDate,
          ),
        ).future,
      );
      ref.invalidate(challengesProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(challengeResponseMessage(response))),
        );
      }
    } on StateError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _addToCalendar(
    BuildContext context,
    WidgetRef ref,
    MatchCalendarEntry entry,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    var added = false;
    try {
      added = await ref.read(deviceActionsProvider).addToCalendar(entry);
    } on Exception {
      added = false;
    }
    if (!added) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No calendar app could take this match.')),
      );
    }
  }

  Future<void> _submitResult(
    BuildContext context,
    WidgetRef ref,
    Challenge challenge,
    String userId,
    Map<String, Player> playersById,
  ) async {
    final score = await showDialog<String>(
      context: context,
      builder: (context) => _ScoreDialog(
        challengerName: _nameFor(challenge.challengerId, userId, playersById),
        challengedName: _nameFor(challenge.challengedId, userId, playersById),
      ),
    );
    if (score == null || !context.mounted) {
      return;
    }

    try {
      await ref.read(
        resultSubmissionProvider(
          ResultSubmissionRequest(
            challengeId: challenge.id,
            submittedBy: userId,
            score: score,
            submittedAt: DateTime.now(),
          ),
        ).future,
      );
      ref.invalidate(resultsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Result submitted.')));
      }
    } on StateError catch (error) {
      if (!context.mounted) {
        return;
      }
      _showResultError(context, error.message);
    } on FormatException catch (error) {
      if (!context.mounted) {
        return;
      }
      _showResultError(context, error.message);
    }
  }

  Future<void> _transitionResult(
    BuildContext context,
    WidgetRef ref,
    MatchResult result,
    String userId,
    ResultStatus status,
  ) async {
    try {
      await ref.read(
        resultTransitionProvider(
          ResultTransitionRequest(
            resultId: result.id,
            actorId: userId,
            status: status,
          ),
        ).future,
      );
      ref.invalidate(resultsProvider);
      ref.invalidate(challengesProvider);
      ref.invalidate(rankingProvider);
      if (context.mounted) {
        final message = resultTransitionMessage(status);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } on StateError catch (error) {
      if (!context.mounted) {
        return;
      }
      _showResultError(context, error.message);
    } on FirebaseFunctionsException catch (error) {
      if (!context.mounted) {
        return;
      }
      _showResultError(context, error.message ?? 'Unable to update result.');
    }
  }

  void _showResultError(BuildContext context, String message) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }
}

String _nameFor(
  String playerId,
  String viewerId,
  Map<String, Player> playersById,
) {
  if (playerId == viewerId) {
    return 'You';
  }
  return playersById[playerId]?.displayName ?? 'Opponent';
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    this.urgent = false,
  });

  final String title;
  final int count;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.xl,
          bottom: AppSpacing.md,
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: urgent ? colors.error : colors.outline,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '$title · $count',
              style: theme.textTheme.titleSmall?.copyWith(
                color: urgent ? colors.onSurface : colors.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three counters at the top of the list: a quick read of the workload.
class _ChallengeSummary extends StatelessWidget {
  const _ChallengeSummary({
    required this.actionNeeded,
    required this.upcoming,
    required this.history,
  });

  final int actionNeeded;
  final int upcoming;
  final int history;

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, int value, IconData icon, StatusTone tone) {
      final theme = Theme.of(context);
      return Expanded(
        child: Semantics(
          container: true,
          label: '$label: $value',
          excludeSemantics: true,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconTile(icon: icon, tone: tone, size: 32),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '$value',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tile(
          'To do',
          actionNeeded,
          Icons.priority_high_rounded,
          actionNeeded > 0 ? StatusTone.warning : StatusTone.neutral,
        ),
        const SizedBox(width: AppSpacing.sm),
        tile('Upcoming', upcoming, Icons.event_rounded, StatusTone.info),
        const SizedBox(width: AppSpacing.sm),
        tile('Played', history, Icons.history_rounded, StatusTone.neutral),
      ],
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.currentUserId,
    required this.result,
    required this.playersById,
    required this.now,
    required this.onSubmitResult,
    required this.onTransitionResult,
    required this.onRespond,
    required this.onAddToCalendar,
  });

  final Challenge challenge;
  final String currentUserId;
  final MatchResult? result;
  final Map<String, Player> playersById;
  final DateTime now;
  final VoidCallback onSubmitResult;
  final void Function(MatchResult result, ResultStatus status)
  onTransitionResult;
  final ValueChanged<ChallengeStatus> onRespond;
  final ValueChanged<MatchCalendarEntry> onAddToCalendar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isIncoming = challenge.challengedId == currentUserId;
    final opponentId = isIncoming
        ? challenge.challengerId
        : challenge.challengedId;
    final opponent = playersById[opponentId];
    final opponentName = opponent?.displayName ?? 'Opponent';
    final result = this.result;
    final matchDate = challenge.proposedDate;

    final details = <Widget>[
      if (matchDate != null)
        _InfoLine(
          icon: Icons.event_outlined,
          text: 'Match: ${friendlyDay(matchDate, now: now)}',
        ),
      if (challenge.status == ChallengeStatus.alternativeDateProposed &&
          challenge.alternativeDate != null)
        _InfoLine(
          icon: Icons.edit_calendar_outlined,
          text:
              'Proposed new date: '
              '${friendlyDay(challenge.alternativeDate!, now: now)}',
        ),
      if (result != null)
        _InfoLine(
          icon: Icons.scoreboard_outlined,
          text: 'Result: ${result.score}',
          emphasised: true,
        ),
    ];
    final deadline = _deadline();

    final calendarEntry = result == null
        ? MatchCalendarEntry.forChallenge(challenge, opponentName: opponentName)
        : null;
    final actions = _actions(context);
    final isGod = challenge.type == ChallengeType.god;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              0,
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    PlayerAvatar(
                      displayName: opponentName,
                      photoUrl: opponent?.photoUrl,
                      radius: 24,
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Tooltip(
                        message: isIncoming ? 'Incoming' : 'Outgoing',
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: isIncoming
                                ? colors.tertiaryContainer
                                : colors.primaryContainer,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.surfaceContainerLowest,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            isIncoming
                                ? Icons.south_west_rounded
                                : Icons.north_east_rounded,
                            size: 12,
                            color: isIncoming
                                ? colors.onTertiaryContainer
                                : colors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opponentName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          Icon(
                            isGod
                                ? Icons.handshake_outlined
                                : Icons.sports_tennis_rounded,
                            size: 14,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              '${isIncoming ? 'Incoming' : 'Outgoing'} '
                              '${challenge.type.label} challenge',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      StatusChip(
                        result != null
                            ? resultStatusLabel(
                                result.status,
                                submittedByViewer:
                                    result.submittedBy == currentUserId,
                              )
                            : challengeStatusLabel(
                                challenge.status,
                                isIncoming: isIncoming,
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (details.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                0,
              ),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: AppRadii.controlRadius,
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Column(children: details),
            ),
          if (deadline != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                0,
              ),
              child: Callout(message: deadline, tone: StatusTone.warning),
            ),
          if (actions.isNotEmpty || calendarEntry != null) ...[
            const SizedBox(height: AppSpacing.lg),
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if (calendarEntry != null)
                    TextButton.icon(
                      onPressed: () => onAddToCalendar(calendarEntry),
                      icon: const Icon(Icons.event_available_outlined),
                      label: const Text('Add to calendar'),
                    ),
                  ...actions,
                ],
              ),
            ),
          ] else
            const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  String? _deadline() {
    final isIncoming = challenge.challengedId == currentUserId;
    final result = this.result;
    if (challenge.status == ChallengeStatus.pending && isIncoming) {
      return friendlyDay(challenge.createdAt, now: now) == 'Today'
          ? 'Reply today. Unanswered challenges may count as a walkover.'
          : 'Reply was due ${friendlyDay(challenge.createdAt, now: now)}.';
    }
    if (challenge.status == ChallengeStatus.accepted && result == null) {
      final matchDate = challenge.proposedDate;
      if (matchDate == null) {
        return 'Submit the score on match day before 8:00 pm.';
      }
      return isMatchDayReached(challenge, now)
          ? 'Submit the score before 8:00 pm '
                '${friendlyDay(matchDate, now: now).toLowerCase()}.'
          : 'You can submit the score on match day, before 8:00 pm.';
    }
    if (result?.status == ResultStatus.submitted &&
        result?.submittedBy != currentUserId) {
      return 'Check the score, then confirm or dispute it.';
    }
    return null;
  }

  List<Widget> _actions(BuildContext context) {
    final isIncoming = challenge.challengedId == currentUserId;
    final result = this.result;
    if (isIncoming && challenge.status == ChallengeStatus.pending) {
      return [
        TextButton(
          onPressed: () => onRespond(ChallengeStatus.rejected),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Decline'),
        ),
        OutlinedButton(
          onPressed: () => onRespond(ChallengeStatus.alternativeDateProposed),
          child: const Text('Propose new date'),
        ),
        FilledButton(
          onPressed: () => onRespond(ChallengeStatus.accepted),
          child: const Text('Accept'),
        ),
      ];
    }
    if (!isIncoming &&
        challenge.status == ChallengeStatus.alternativeDateProposed) {
      return [
        TextButton(
          onPressed: () => onRespond(ChallengeStatus.rejected),
          child: const Text('Decline date'),
        ),
        FilledButton(
          onPressed: () => onRespond(ChallengeStatus.accepted),
          child: const Text('Accept new date'),
        ),
      ];
    }
    if (challenge.status == ChallengeStatus.accepted &&
        result == null &&
        isMatchDayReached(challenge, now)) {
      return [
        FilledButton(
          onPressed: onSubmitResult,
          child: const Text('Submit result'),
        ),
      ];
    }
    if (result != null &&
        result.status == ResultStatus.submitted &&
        result.submittedBy != currentUserId) {
      return [
        OutlinedButton(
          onPressed: () => onTransitionResult(result, ResultStatus.disputed),
          child: const Text('Dispute'),
        ),
        FilledButton(
          onPressed: () => onTransitionResult(result, ResultStatus.confirmed),
          child: const Text('Confirm'),
        ),
      ];
    }
    return const [];
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.text,
    this.emphasised = false,
  });

  final IconData icon;
  final String text;
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 18,
            color: emphasised ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: emphasised
                  ? theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    )
                  : theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurface,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Set-by-set score entry. Returns the score as "6-4, 3-6, 6-2" with the
/// challenger's games first, matching the backend format.
class _ScoreDialog extends StatefulWidget {
  const _ScoreDialog({
    required this.challengerName,
    required this.challengedName,
  });

  final String challengerName;
  final String challengedName;

  @override
  State<_ScoreDialog> createState() => _ScoreDialogState();
}

class _ScoreDialogState extends State<_ScoreDialog> {
  static const _maxSets = 5;
  final _sets = <(TextEditingController, TextEditingController)>[];
  String? _error;

  @override
  void initState() {
    super.initState();
    _addSet();
    _addSet();
  }

  void _addSet() {
    _sets.add((TextEditingController(), TextEditingController()));
  }

  @override
  void dispose() {
    for (final (a, b) in _sets) {
      a.dispose();
      b.dispose();
    }
    super.dispose();
  }

  String? _buildScore() {
    final parts = <String>[];
    for (var index = 0; index < _sets.length; index++) {
      final (a, b) = _sets[index];
      final left = a.text.trim();
      final right = b.text.trim();
      if (left.isEmpty && right.isEmpty) {
        continue;
      }
      if (left.isEmpty || right.isEmpty) {
        _error = 'Enter both scores for set ${index + 1}.';
        return null;
      }
      if (left == right) {
        _error = 'Set ${index + 1} cannot be a draw.';
        return null;
      }
      parts.add('$left-$right');
    }
    if (parts.isEmpty) {
      _error = 'Enter at least one set.';
      return null;
    }
    final score = parts.join(', ');
    if (!MatchScore.isValid(score)) {
      _error = 'Check the set scores.';
      return null;
    }
    try {
      MatchScore.challengerWon(score);
    } on FormatException {
      _error = 'The score needs a clear winner.';
      return null;
    }
    return score;
  }

  void _submit() {
    setState(() => _error = null);
    final score = _buildScore();
    if (score == null) {
      setState(() {});
      return;
    }
    Navigator.pop(context, score);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget gamesField(TextEditingController controller, String label) {
      return Expanded(
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          decoration: InputDecoration(
            hintText: '0',
            semanticCounterText: label,
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
      );
    }

    return AlertDialog(
      title: const Text('Submit match result'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter games won in each set. Your opponent will confirm it.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                const SizedBox(width: 48),
                Expanded(
                  child: Text(
                    widget.challengerName,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    widget.challengedName,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            for (var index = 0; index < _sets.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      child: Text(
                        'Set ${index + 1}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    gamesField(
                      _sets[index].$1,
                      '${widget.challengerName} games, set ${index + 1}',
                    ),
                    const SizedBox(width: AppSpacing.md),
                    gamesField(
                      _sets[index].$2,
                      '${widget.challengedName} games, set ${index + 1}',
                    ),
                  ],
                ),
              ),
            if (_sets.length < _maxSets)
              TextButton.icon(
                onPressed: () => setState(_addSet),
                icon: const Icon(Icons.add),
                label: const Text('Add set'),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Submit')),
      ],
    );
  }
}
