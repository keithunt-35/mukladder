import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/access_screens.dart';
import '../../../app/presentation/date_labels.dart';
import '../../../app/presentation/match_date_picker.dart';
import '../../../app/presentation/status_chip.dart';
import '../../../app/presentation/status_labels.dart';
import '../../../app/theme/app_tokens.dart';
import '../../auth/application/auth_providers.dart';
import '../../ladder/application/ranking_providers.dart';
import '../../results/application/result_providers.dart';
import '../../results/domain/match_result.dart';
import '../application/challenge_providers.dart';
import '../domain/challenge.dart';

class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const AuthenticationRequiredScreen();
    }
    final challenges = ref.watch(challengesProvider);

    return Scaffold(
      appBar: AppBar(title: const AppBrandLockup(compact: true)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: challenges.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) =>
              const Center(child: Text('Unable to load challenges.')),
          data: (items) {
            final relevant = items
                .where(
                  (challenge) =>
                      challenge.challengedId == user.id ||
                      challenge.challengerId == user.id,
                )
                .toList();
            if (relevant.isEmpty) {
              return const Center(child: Text('No challenges yet.'));
            }

            return ListView(
              children: relevant
                  .map(
                    (challenge) => _ChallengeCard(
                      challenge: challenge,
                      currentUserId: user.id,
                      result: ref
                          .watch(resultsProvider)
                          .maybeWhen(
                            data: (results) {
                              final matching = results
                                  .where(
                                    (result) =>
                                        result.challengeId == challenge.id,
                                  )
                                  .toList();
                              return matching.isEmpty ? null : matching.first;
                            },
                            orElse: () => null,
                          ),
                      onSubmitResult: () =>
                          _submitResult(context, ref, challenge, user.id),
                      onTransitionResult: (result, status) => _transitionResult(
                        context,
                        ref,
                        result,
                        user.id,
                        status,
                      ),
                      onRespond: (response) =>
                          _respond(context, ref, challenge, user.id, response),
                    ),
                  )
                  .toList(),
            );
          },
        ),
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

  Future<void> _submitResult(
    BuildContext context,
    WidgetRef ref,
    Challenge challenge,
    String userId,
  ) async {
    final score = await showDialog<String>(
      context: context,
      builder: (context) => const _ScoreDialog(),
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

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.currentUserId,
    required this.result,
    required this.onSubmitResult,
    required this.onTransitionResult,
    required this.onRespond,
  });

  final Challenge challenge;
  final String currentUserId;
  final MatchResult? result;
  final VoidCallback onSubmitResult;
  final void Function(MatchResult result, ResultStatus status)
  onTransitionResult;
  final ValueChanged<ChallengeStatus> onRespond;

  @override
  Widget build(BuildContext context) {
    final isIncoming = challenge.challengedId == currentUserId;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${isIncoming ? 'Incoming' : 'Outgoing'} '
                    '${challenge.type.label} challenge',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                StatusChip(
                  challengeStatusLabel(
                    challenge.status,
                    isIncoming: isIncoming,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (challenge.proposedDate != null)
              Text(
                'Match date: ${_formatChallengeDate(challenge.proposedDate!)}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            if (challenge.status == ChallengeStatus.alternativeDateProposed &&
                challenge.alternativeDate != null)
              Text(
                'Proposed alternative: '
                '${_formatChallengeDate(challenge.alternativeDate!)}',
              ),
            if (challenge.status == ChallengeStatus.accepted &&
                result == null) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: onSubmitResult,
                child: const Text('Submit result'),
              ),
            ],
            if (result != null) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Result: ${result!.score}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  StatusChip(
                    resultStatusLabel(
                      result!.status,
                      submittedByViewer: result!.submittedBy == currentUserId,
                    ),
                  ),
                ],
              ),
              if (result!.status == ResultStatus.submitted &&
                  result!.submittedBy != currentUserId &&
                  (challenge.challengerId == currentUserId ||
                      challenge.challengedId == currentUserId)) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton(
                      onPressed: () =>
                          onTransitionResult(result!, ResultStatus.confirmed),
                      child: const Text('Confirm'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () =>
                          onTransitionResult(result!, ResultStatus.disputed),
                      child: const Text('Dispute'),
                    ),
                  ],
                ),
              ],
            ],
            if (isIncoming && challenge.status == ChallengeStatus.pending) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton(
                    onPressed: () => onRespond(ChallengeStatus.accepted),
                    child: const Text('Accept'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => onRespond(ChallengeStatus.rejected),
                    child: const Text('Reject'),
                  ),
                ],
              ),
            ],
            if (isIncoming && challenge.status == ChallengeStatus.pending)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton(
                  onPressed: () =>
                      onRespond(ChallengeStatus.alternativeDateProposed),
                  child: const Text('Propose new date'),
                ),
              ),
            if (!isIncoming &&
                challenge.status == ChallengeStatus.alternativeDateProposed)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: () => onRespond(ChallengeStatus.accepted),
                      child: const Text('Accept new date'),
                    ),
                    OutlinedButton(
                      onPressed: () => onRespond(ChallengeStatus.rejected),
                      child: const Text('Reject proposal'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _formatChallengeDate(DateTime date) => friendlyDay(date);

class _ScoreDialog extends StatefulWidget {
  const _ScoreDialog();

  @override
  State<_ScoreDialog> createState() => _ScoreDialogState();
}

class _ScoreDialogState extends State<_ScoreDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Submit match result'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Either player can report the score; the opponent reviews it.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'Score (challenger first)',
              hintText: '6-4, 6-3',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Submit'),
        ),
      ],
    );
  }
}
