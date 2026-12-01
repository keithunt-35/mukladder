import 'challenge.dart';

/// A calendar event for an accepted ladder match.
///
/// The app stores only the match day (no start time), so the event is an
/// all-day event on that day in the phone's local time.
class MatchCalendarEntry {
  const MatchCalendarEntry({
    required this.title,
    required this.description,
    required this.day,
  });

  final String title;
  final String description;

  /// Local midnight at the start of the match day.
  final DateTime day;

  DateTime get start => day;

  /// All-day events end at the start of the following day.
  DateTime get end => DateTime(day.year, day.month, day.day + 1);

  /// Returns null unless [challenge] is accepted and has a match date.
  static MatchCalendarEntry? forChallenge(
    Challenge challenge, {
    required String opponentName,
  }) {
    final date = challenge.proposedDate;
    if (challenge.status != ChallengeStatus.accepted || date == null) {
      return null;
    }
    final local = date.toLocal();
    final type = switch (challenge.type) {
      ChallengeType.normal => 'Normal',
      ChallengeType.god => 'G.O.D.',
    };
    return MatchCalendarEntry(
      title: 'Tennis ladder match vs $opponentName',
      description:
          'MUK Tennis Ladder $type challenge against $opponentName. '
          'Submit the score in MUKLadder on match day before 8:00 p.m.',
      day: DateTime(local.year, local.month, local.day),
    );
  }
}
