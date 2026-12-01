import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/app/presentation/status_labels.dart';
import 'package:mukladder/features/challenges/domain/challenge.dart';
import 'package:mukladder/features/challenges/presentation/challenge_sections.dart';
import 'package:mukladder/features/disputes/application/dispute_providers.dart';
import 'package:mukladder/features/disputes/data/dispute_repository.dart';
import 'package:mukladder/features/disputes/domain/disputed_result.dart';
import 'package:mukladder/features/disputes/presentation/dispute_queue_card.dart';
import 'package:mukladder/features/results/domain/match_result.dart';

class _RecordingDisputes implements DisputeRepository {
  _RecordingDisputes(this.items);

  final List<DisputedResult> items;
  final calls = <(String, DisputeDecision, String, String?)>[];
  String? failWith;

  @override
  Stream<List<DisputedResult>> watchDisputes() => Stream.value(items);

  @override
  Future<void> resolve({
    required String resultId,
    required DisputeDecision decision,
    required String reason,
    String? correctedScore,
  }) async {
    if (failWith != null) throw StateError(failWith!);
    calls.add((resultId, decision, reason, correctedScore));
  }
}

const _dispute = DisputedResult(
  resultId: 'r1',
  challengerName: 'Amina',
  challengedName: 'Brian',
  submittedByName: 'Amina',
  disputedByName: 'Brian',
  score: '6-4, 6-4',
);

Future<_RecordingDisputes> _pump(WidgetTester tester) async {
  final repository = _RecordingDisputes([_dispute]);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [disputeRepositoryProvider.overrideWithValue(repository)],
      child: const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: DisputeQueueCard())),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  test('voided results are labelled and filed under history', () {
    expect(
      resultStatusLabel(ResultStatus.voided, submittedByViewer: true).text,
      'Voided',
    );
    expect(DisputeDecision.voidMatch.wireName, 'void');
    expect(DisputeDecision.correct.wireName, 'correct');
    final challenge = Challenge(
      id: 'c',
      challengerId: 'a',
      challengedId: 'b',
      type: ChallengeType.normal,
      status: ChallengeStatus.accepted,
      createdAt: DateTime(2026, 12, 1),
    );
    final result = MatchResult(
      id: 'r',
      challengeId: 'c',
      submittedBy: 'a',
      score: '6-4, 6-4',
      status: ResultStatus.voided,
      submittedAt: DateTime(2026, 12, 1),
    );
    expect(
      challengeSectionFor(
        challenge: challenge,
        result: result,
        viewerId: 'a',
        now: DateTime(2026, 12, 2),
      ),
      ChallengeSection.history,
    );
  });

  testWidgets('Admin upholds a dispute with a reason', (tester) async {
    final repository = await _pump(tester);
    expect(find.text('Amina vs Brian'), findsOneWidget);
    await tester.tap(find.text('Decide'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Confirm decision'));
    await tester.pump();
    expect(find.text('Write a short reason for the decision.'), findsOneWidget);
    expect(repository.calls, isEmpty);

    await tester.enterText(
      find.widgetWithText(TextField, 'Reason (shared with both players)'),
      'Witnesses confirm the score',
    );
    await tester.tap(find.text('Confirm decision'));
    await tester.pumpAndSettle();

    expect(repository.calls.single, (
      'r1',
      DisputeDecision.uphold,
      'Witnesses confirm the score',
      null,
    ));
    expect(
      find.text('Score upheld. The ladder has been updated.'),
      findsOneWidget,
    );
  });

  testWidgets('correcting needs a valid score with a clear winner', (
    tester,
  ) async {
    final repository = await _pump(tester);
    await tester.tap(find.text('Decide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Correct the score'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Reason (shared with both players)'),
      'Score sheet signed by both',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Corrected score'),
      '6-4, 4-6',
    );
    await tester.tap(find.text('Confirm decision'));
    await tester.pump();
    expect(find.textContaining('clear winner'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Corrected score'),
      '3-6, 2-6',
    );
    await tester.tap(find.text('Confirm decision'));
    await tester.pumpAndSettle();
    expect(repository.calls.single.$2, DisputeDecision.correct);
    expect(repository.calls.single.$4, '3-6, 2-6');
  });

  testWidgets('a server refusal keeps the dialog open with the message', (
    tester,
  ) async {
    final repository = await _pump(tester);
    repository.failWith = 'Only disputed results can be resolved.';
    await tester.tap(find.text('Decide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Void the match'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Reason (shared with both players)'),
      'Match was not completed',
    );
    await tester.tap(find.text('Confirm decision'));
    await tester.pumpAndSettle();
    expect(find.text('Only disputed results can be resolved.'), findsOneWidget);
    expect(find.text('Decide the dispute'), findsOneWidget);
  });
}
