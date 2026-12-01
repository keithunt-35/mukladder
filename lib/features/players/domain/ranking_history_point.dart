/// Why a player's position changed.
enum RankingChangeReason { joined, match, newPlayerPlaced, inactivity, other }

/// One recorded ladder position for a player.
class RankingHistoryPoint {
  const RankingHistoryPoint({
    required this.position,
    required this.at,
    this.previousPosition,
    this.reason = RankingChangeReason.other,
  }) : assert(position > 0);

  final int position;
  final int? previousPosition;
  final RankingChangeReason reason;
  final DateTime at;

  static RankingChangeReason reasonFrom(Object? value) =>
      RankingChangeReason.values.asNameMap()[value] ??
      RankingChangeReason.other;
}

/// Points in time order, with the current position appended when it differs
/// from the last recorded one (older players have no recorded history).
List<RankingHistoryPoint> rankingTimeline(
  List<RankingHistoryPoint> history, {
  required int? currentPosition,
  required DateTime now,
}) {
  final points = [...history]..sort((a, b) => a.at.compareTo(b.at));
  if (currentPosition != null &&
      (points.isEmpty || points.last.position != currentPosition)) {
    points.add(RankingHistoryPoint(position: currentPosition, at: now));
  }
  return points;
}
