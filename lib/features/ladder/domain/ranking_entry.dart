import '../../players/domain/player.dart';

class RankingEntry {
  const RankingEntry({
    required this.player,
    required this.position,
    this.previousPosition,
    this.movedAt,
  }) : assert(position > 0);

  final Player player;
  final int position;

  /// Position before the most recent server ranking change, if known.
  final int? previousPosition;

  /// When the most recent ranking change took effect, if known.
  final DateTime? movedAt;

  /// Places gained (positive) or lost (negative) in the change that took
  /// effect within [window] of [now]; 0 when there is no recent change.
  int recentMovement({
    DateTime? now,
    Duration window = const Duration(days: 7),
  }) {
    final previous = previousPosition;
    final changedAt = movedAt;
    if (previous == null || changedAt == null) {
      return 0;
    }
    final reference = now ?? DateTime.now();
    if (reference.difference(changedAt) > window) {
      return 0;
    }
    return previous - position;
  }
}
