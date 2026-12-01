import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/features/challenges/domain/challenge.dart';
import 'package:mukladder/features/players/domain/ranking_history_point.dart';
import 'package:mukladder/features/players/presentation/player_insights.dart';
import 'package:mukladder/features/results/domain/match_result.dart';
import 'package:mukladder/features/results/domain/player_match_history_entry.dart';
import 'package:mukladder/features/results/domain/player_stats.dart';

PlayerMatchHistoryEntry _match(
  String opponent,
  bool? won,
  int day, {
  ResultStatus status = ResultStatus.confirmed,
}) => PlayerMatchHistoryEntry(
  challengeId: '$opponent-$day',
  opponentId: opponent,
  opponentName: 'Name $opponent',
  score: '6-4, 6-4',
  status: status,
  challengeType: ChallengeType.normal,
  playedAt: DateTime(2026, 11, day),
  viewerWon: won,
);

void main() {
  group('PlayerStats', () {
    test('no matches gives an empty record', () {
      final stats = PlayerStats.fromHistory(const []);
      expect(stats.played, 0);
      expect(stats.winRate, isNull);
      expect(stats.streakLabel, '–');
      expect(stats.headToHead, isEmpty);
    });

    test('counts only confirmed results with a known winner', () {
      final stats = PlayerStats.fromHistory([
        _match('a', true, 1),
        _match('a', false, 2, status: ResultStatus.submitted),
        _match('b', false, 3, status: ResultStatus.disputed),
        _match('b', null, 4),
      ]);
      expect(stats.wins, 1);
      expect(stats.losses, 0);
    });

    test('streak follows the most recent matches regardless of list order', () {
      final stats = PlayerStats.fromHistory([
        _match('a', false, 10),
        _match('b', true, 1),
        _match('a', false, 12),
        _match('c', false, 11),
      ]);
      expect(stats.streak, -3);
      expect(stats.streakLabel, 'L3');
      expect(stats.winRate, 25);
    });

    test('head-to-head groups by opponent, most played first', () {
      final stats = PlayerStats.fromHistory([
        _match('a', true, 1),
        _match('b', true, 2),
        _match('b', false, 3),
        _match('b', true, 4),
      ]);
      expect(stats.headToHead.map((h) => h.opponentName), ['Name b', 'Name a']);
      expect(stats.headToHead.first.wins, 2);
      expect(stats.headToHead.first.losses, 1);
    });
  });

  group('rankingTimeline', () {
    final now = DateTime(2026, 12, 1);
    RankingHistoryPoint point(int position, int day) =>
        RankingHistoryPoint(position: position, at: DateTime(2026, 11, day));

    test('sorts by time and appends the current position when it differs', () {
      final points = rankingTimeline(
        [point(3, 10), point(5, 1)],
        currentPosition: 2,
        now: now,
      );
      expect(points.map((p) => p.position), [5, 3, 2]);
      expect(points.last.at, now);
    });

    test('does not duplicate the current position', () {
      final points = rankingTimeline(
        [point(5, 1), point(3, 10)],
        currentPosition: 3,
        now: now,
      );
      expect(points.map((p) => p.position), [5, 3]);
    });

    test('players without history still get their current position', () {
      expect(
        rankingTimeline(const [], currentPosition: 4, now: now).single.position,
        4,
      );
      expect(
        rankingTimeline(const [], currentPosition: null, now: now),
        isEmpty,
      );
    });

    test('unknown reasons map to other', () {
      expect(
        RankingHistoryPoint.reasonFrom('match'),
        RankingChangeReason.match,
      );
      expect(RankingHistoryPoint.reasonFrom('nope'), RankingChangeReason.other);
      expect(RankingHistoryPoint.reasonFrom(null), RankingChangeReason.other);
    });

    test('chart description summarises the journey', () {
      expect(
        rankingChartDescription([point(5, 1), point(2, 5), point(3, 9)]),
        'Ranking history chart: from #5 to #3 over 3 changes. '
        'Best position #2.',
      );
    });
  });
}
