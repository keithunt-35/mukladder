class AdminOverview {
  const AdminOverview({
    required this.totalPlayers,
    required this.activePlayers,
    required this.pendingChallenges,
    required this.unresolvedResults,
    required this.auditEvents,
    this.paymentsToVerify = 0,
    this.matchesThisWeek = 0,
  });

  final int totalPlayers;
  final int activePlayers;
  final int pendingChallenges;
  final int unresolvedResults;
  final int auditEvents;

  /// Join requests where the player reported a payment reference.
  final int paymentsToVerify;

  /// Challenges completed in the last seven days.
  final int matchesThisWeek;
}
