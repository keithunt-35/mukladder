import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/presentation/date_labels.dart';
import '../../../app/theme/app_tokens.dart';
import '../../results/domain/match_score.dart';
import '../application/dispute_providers.dart';
import '../data/dispute_repository.dart';
import '../domain/disputed_result.dart';

/// Admin workspace list of disputed scores, each with a Decide action.
class DisputeQueueCard extends ConsumerWidget {
  const DisputeQueueCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final disputes = ref.watch(disputedResultsProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.gavel_outlined),
                const SizedBox(width: AppSpacing.sm),
                Text('Disputed results', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            disputes.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.error_outline),
                title: const Text('Unable to load disputes'),
                trailing: TextButton(
                  onPressed: () => ref.invalidate(disputedResultsProvider),
                  child: const Text('Try again'),
                ),
              ),
              data: (items) => items.isEmpty
                  ? const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.check_circle_outline),
                      title: Text('No disputes to decide'),
                    )
                  : Column(
                      children: [
                        for (final item in items)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${item.challengerName} vs '
                              '${item.challengedName}',
                            ),
                            subtitle: Text(
                              'Score ${item.score} · submitted by '
                              '${item.submittedByName}'
                              '${item.disputedByName == null ? '' : ' · disputed by ${item.disputedByName}'}'
                              '${item.matchDate == null ? '' : ' · ${friendlyDay(item.matchDate!)}'}',
                            ),
                            isThreeLine: true,
                            trailing: FilledButton.tonal(
                              onPressed: () => _decide(context, ref, item),
                              child: const Text('Decide'),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    DisputedResult dispute,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final decision = await showDialog<DisputeDecision>(
      context: context,
      builder: (_) => DisputeDecisionDialog(
        dispute: dispute,
        repository: ref.read(disputeRepositoryProvider),
      ),
    );
    if (decision == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (decision) {
          DisputeDecision.uphold =>
            'Score upheld. The ladder has been updated.',
          DisputeDecision.correct =>
            'Score corrected. The ladder has been updated.',
          DisputeDecision.voidMatch => 'Match voided. Rankings are unchanged.',
        }),
      ),
    );
  }
}

/// Lets the Admin choose uphold / correct / void with a written reason.
class DisputeDecisionDialog extends StatefulWidget {
  const DisputeDecisionDialog({
    required this.dispute,
    required this.repository,
    super.key,
  });

  final DisputedResult dispute;
  final DisputeRepository repository;

  @override
  State<DisputeDecisionDialog> createState() => _DisputeDecisionDialogState();
}

class _DisputeDecisionDialogState extends State<DisputeDecisionDialog> {
  final _reason = TextEditingController();
  final _score = TextEditingController();
  DisputeDecision _decision = DisputeDecision.uphold;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    _score.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason.text.trim();
    final score = _score.text.trim();
    String? error;
    if (reason.length < 5) {
      error = 'Write a short reason for the decision.';
    } else if (_decision == DisputeDecision.correct) {
      var clearWinner = MatchScore.isValid(score);
      if (clearWinner) {
        try {
          MatchScore.challengerWon(score);
        } on FormatException {
          clearWinner = false;
        }
      }
      if (!clearWinner) {
        error =
            'Enter the corrected score with the challenger first, such as '
            '6-4, 6-3, with a clear winner.';
      }
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.resolve(
        resultId: widget.dispute.resultId,
        decision: _decision,
        reason: reason,
        correctedScore: _decision == DisputeDecision.correct ? score : null,
      );
      if (mounted) Navigator.of(context).pop(_decision);
    } on StateError catch (failure) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failure.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dispute = widget.dispute;
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Decide the dispute'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${dispute.challengerName} (challenger) vs '
              '${dispute.challengedName}\nSubmitted score: ${dispute.score}',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            RadioGroup<DisputeDecision>(
              groupValue: _decision,
              onChanged: (value) {
                if (value != null && !_busy) {
                  setState(() => _decision = value);
                }
              },
              child: Column(
                children: [
                  for (final option in DisputeDecision.values)
                    RadioListTile<DisputeDecision>(
                      value: option,
                      contentPadding: EdgeInsets.zero,
                      title: Text(option.label),
                      subtitle: Text(option.explanation),
                    ),
                ],
              ),
            ),
            if (_decision == DisputeDecision.correct)
              TextField(
                controller: _score,
                enabled: !_busy,
                keyboardType: TextInputType.visiblePassword,
                decoration: const InputDecoration(
                  labelText: 'Corrected score',
                  helperText: 'Challenger first, e.g. 6-4, 3-6, 6-2',
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _reason,
              enabled: !_busy,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Reason (shared with both players)',
              ),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Saving…' : 'Confirm decision'),
        ),
      ],
    );
  }
}
