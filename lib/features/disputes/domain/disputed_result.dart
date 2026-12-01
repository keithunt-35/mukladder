/// A disputed match result waiting for the Admin's decision.
class DisputedResult {
  const DisputedResult({
    required this.resultId,
    required this.challengerName,
    required this.challengedName,
    required this.submittedByName,
    required this.score,
    this.disputedByName,
    this.matchDate,
    this.disputedAt,
  });

  final String resultId;
  final String challengerName;
  final String challengedName;
  final String submittedByName;
  final String? disputedByName;

  /// Challenger's games first.
  final String score;
  final DateTime? matchDate;
  final DateTime? disputedAt;
}

enum DisputeDecision {
  uphold('Uphold the score', 'Keep the submitted score; the ladder updates.'),
  correct('Correct the score', 'Enter the right score; the ladder updates.'),
  voidMatch('Void the match', 'No result and no ranking change.');

  const DisputeDecision(this.label, this.explanation);

  final String label;
  final String explanation;

  /// Value expected by the `resolveDisputedResult` Cloud Function.
  String get wireName => this == DisputeDecision.voidMatch ? 'void' : name;
}
