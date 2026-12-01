import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/features/ladder/domain/ranking_entry.dart';
import 'package:mukladder/features/players/domain/player.dart';

void main() {
  const player = Player(id: 'p1', displayName: 'Player');
  final now = DateTime(2026, 11, 10, 12);

  test('reports places gained or lost in the last week', () {
    final up = RankingEntry(
      player: player,
      position: 3,
      previousPosition: 5,
      movedAt: DateTime(2026, 11, 9),
    );
    final down = RankingEntry(
      player: player,
      position: 6,
      previousPosition: 5,
      movedAt: DateTime(2026, 11, 9),
    );
    expect(up.recentMovement(now: now), 2);
    expect(down.recentMovement(now: now), -1);
  });

  test('ignores old or unknown movement', () {
    final old = RankingEntry(
      player: player,
      position: 3,
      previousPosition: 5,
      movedAt: DateTime(2026, 10, 1),
    );
    const unknown = RankingEntry(player: player, position: 3);
    expect(old.recentMovement(now: now), 0);
    expect(unknown.recentMovement(now: now), 0);
  });
}
