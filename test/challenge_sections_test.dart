import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/features/challenges/domain/challenge.dart';
import 'package:mukladder/features/challenges/presentation/challenge_sections.dart';
import 'package:mukladder/features/results/domain/match_result.dart';

void main() {
  final now = DateTime(2026, 11, 5, 10);

  Challenge challenge({
    required ChallengeStatus status,
    String challengerId = 'me',
    String challengedId = 'them',
    DateTime? proposedDate,
  }) => Challenge(
    id: 'c1',
    challengerId: challengerId,
    challengedId: challengedId,
    type: ChallengeType.normal,
    status: status,
    createdAt: DateTime(2026, 11, 4),
    proposedDate: proposedDate,
  );

  MatchResult result(ResultStatus status, String submittedBy) => MatchResult(
    id: 'r1',
    challengeId: 'c1',
    submittedBy: submittedBy,
    score: '6-4, 6-3',
    status: status,
    submittedAt: now,
  );

  ChallengeSection section(Challenge c, [MatchResult? r]) =>
      challengeSectionFor(challenge: c, result: r, viewerId: 'me', now: now);

  test('incoming pending challenges need action; outgoing ones wait', () {
    expect(
      section(
        challenge(
          status: ChallengeStatus.pending,
          challengerId: 'them',
          challengedId: 'me',
        ),
      ),
      ChallengeSection.actionNeeded,
    );
    expect(
      section(challenge(status: ChallengeStatus.pending)),
      ChallengeSection.upcoming,
    );
  });

  test('accepted matches need a result only from match day', () {
    expect(
      section(
        challenge(
          status: ChallengeStatus.accepted,
          proposedDate: DateTime(2026, 11, 5),
        ),
      ),
      ChallengeSection.actionNeeded,
    );
    expect(
      section(
        challenge(
          status: ChallengeStatus.accepted,
          proposedDate: DateTime(2026, 11, 7),
        ),
      ),
      ChallengeSection.upcoming,
    );
  });

  test('a submitted result needs action only from the opponent', () {
    final accepted = challenge(status: ChallengeStatus.accepted);
    expect(
      section(accepted, result(ResultStatus.submitted, 'them')),
      ChallengeSection.actionNeeded,
    );
    expect(
      section(accepted, result(ResultStatus.submitted, 'me')),
      ChallengeSection.upcoming,
    );
  });

  test('finished challenges go to history', () {
    expect(
      section(challenge(status: ChallengeStatus.rejected)),
      ChallengeSection.history,
    );
    expect(
      section(
        challenge(status: ChallengeStatus.accepted),
        result(ResultStatus.confirmed, 'them'),
      ),
      ChallengeSection.history,
    );
  });
}
