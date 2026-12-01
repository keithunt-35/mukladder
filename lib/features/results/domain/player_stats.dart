import 'player_match_history_entry.dart';
import 'match_result.dart';

/// Wins and losses against one opponent.
class HeadToHead {
  const HeadToHead({
    required this.opponentName,
    required this.wins,
    required this.losses,
  });

  final String opponentName;
  final int wins;
  final int losses;

  int get played => wins + losses;
}

/// Record built from confirmed results only; submitted or disputed scores
/// do not count until the opponent confirms them.
class PlayerStats {
  const PlayerStats({
    required this.wins,
    required this.losses,
    required this.streak,
    required this.headToHead,
  });

  factory PlayerStats.fromHistory(List<PlayerMatchHistoryEntry> history) {
    final decided =
        history
            .where(
              (entry) =>
                  entry.status == ResultStatus.confirmed &&
                  entry.viewerWon != null,
            )
            .toList()
          ..sort((a, b) => b.playedAt.compareTo(a.playedAt));

    var wins = 0;
    var losses = 0;
    final byOpponent = <String, (String, int, int)>{};
    for (final entry in decided) {
      final won = entry.viewerWon!;
      won ? wins++ : losses++;
      final key = entry.opponentId ?? entry.opponentName;
      final (name, w, l) = byOpponent[key] ?? (entry.opponentName, 0, 0);
      byOpponent[key] = won ? (name, w + 1, l) : (name, w, l + 1);
    }

    var streak = 0;
    if (decided.isNotEmpty) {
      final latest = decided.first.viewerWon!;
      for (final entry in decided) {
        if (entry.viewerWon != latest) {
          break;
        }
        streak++;
      }
      if (!latest) {
        streak = -streak;
      }
    }

    final headToHead =
        byOpponent.values
            .map(
              (value) => HeadToHead(
                opponentName: value.$1,
                wins: value.$2,
                losses: value.$3,
              ),
            )
            .toList()
          ..sort((a, b) {
            final byPlayed = b.played.compareTo(a.played);
            return byPlayed != 0
                ? byPlayed
                : a.opponentName.compareTo(b.opponentName);
          });

    return PlayerStats(
      wins: wins,
      losses: losses,
      streak: streak,
      headToHead: headToHead,
    );
  }

  final int wins;
  final int losses;

  /// Consecutive results from the most recent match: positive for wins,
  /// negative for losses, 0 with no confirmed matches.
  final int streak;

  /// Opponents, most-played first.
  final List<HeadToHead> headToHead;

  int get played => wins + losses;

  /// Whole-number win percentage, or null before the first confirmed match.
  int? get winRate => played == 0 ? null : (wins * 100 / played).round();

  String get streakLabel => streak == 0
      ? '–'
      : streak > 0
      ? 'W$streak'
      : 'L${-streak}';
}
