import '../../results/domain/match_result.dart';
import '../domain/challenge.dart';

/// Where a challenge appears on the Challenges screen for one viewer.
enum ChallengeSection { actionNeeded, upcoming, history }

DateTime _day(DateTime date) {
  final local = date.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Whether the agreed match day has arrived (today or earlier). Challenges
/// without a match date are treated as playable now.
bool isMatchDayReached(Challenge challenge, DateTime now) {
  final date = challenge.proposedDate;
  return date == null || !_day(date).isAfter(_day(now));
}

/// Sorts a challenge into a section from the viewer's point of view, so the
/// first section only holds things the viewer must do.
ChallengeSection challengeSectionFor({
  required Challenge challenge,
  required MatchResult? result,
  required String viewerId,
  required DateTime now,
}) {
  final status = challenge.status;
  if (status == ChallengeStatus.rejected ||
      status == ChallengeStatus.completed ||
      status == ChallengeStatus.expired ||
      result?.status == ResultStatus.confirmed ||
      result?.status == ResultStatus.disputed ||
      result?.status == ResultStatus.voided) {
    return ChallengeSection.history;
  }
  final isIncoming = challenge.challengedId == viewerId;
  final needsAction =
      (status == ChallengeStatus.pending && isIncoming) ||
      (status == ChallengeStatus.alternativeDateProposed && !isIncoming) ||
      (result?.status == ResultStatus.submitted &&
          result?.submittedBy != viewerId) ||
      (status == ChallengeStatus.accepted &&
          result == null &&
          isMatchDayReached(challenge, now));
  return needsAction
      ? ChallengeSection.actionNeeded
      : ChallengeSection.upcoming;
}
