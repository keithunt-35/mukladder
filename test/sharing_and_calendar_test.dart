import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/features/challenges/domain/challenge.dart';
import 'package:mukladder/features/challenges/domain/match_calendar_entry.dart';
import 'package:mukladder/features/ladder/domain/ranking_entry.dart';
import 'package:mukladder/features/ladder/domain/standings_share_text.dart';
import 'package:mukladder/features/players/domain/player.dart';

Challenge _challenge(ChallengeStatus status, {DateTime? date}) => Challenge(
  id: 'c1',
  challengerId: 'a',
  challengedId: 'b',
  type: ChallengeType.god,
  status: status,
  createdAt: DateTime(2026, 12, 1),
  proposedDate: date,
);

RankingEntry _entry(int position, String name, {int? previous, DateTime? at}) =>
    RankingEntry(
      position: position,
      player: Player(id: name, displayName: name),
      previousPosition: previous,
      movedAt: at,
    );

void main() {
  group('MatchCalendarEntry', () {
    test('accepted challenge becomes an all-day event on match day', () {
      final entry = MatchCalendarEntry.forChallenge(
        _challenge(ChallengeStatus.accepted, date: DateTime(2026, 12, 3, 15)),
        opponentName: 'Amina',
      )!;
      expect(entry.title, 'Tennis ladder match vs Amina');
      expect(entry.description, contains('G.O.D. challenge'));
      expect(entry.description, contains('before 8:00 p.m.'));
      expect(entry.start, DateTime(2026, 12, 3));
      expect(entry.end, DateTime(2026, 12, 4));
    });

    test('event ends on the next day across a month end', () {
      final entry = MatchCalendarEntry.forChallenge(
        _challenge(ChallengeStatus.accepted, date: DateTime(2026, 12, 31)),
        opponentName: 'Amina',
      )!;
      expect(entry.end, DateTime(2027, 1, 1));
    });

    test('no event unless accepted with a date', () {
      expect(
        MatchCalendarEntry.forChallenge(
          _challenge(ChallengeStatus.pending, date: DateTime(2026, 12, 3)),
          opponentName: 'Amina',
        ),
        isNull,
      );
      expect(
        MatchCalendarEntry.forChallenge(
          _challenge(ChallengeStatus.accepted),
          opponentName: 'Amina',
        ),
        isNull,
      );
    });
  });

  group('standingsShareText', () {
    final now = DateTime(2026, 12, 1, 10);

    test('lists players in position order with recent movement', () {
      final text = standingsShareText([
        _entry(2, 'Bob', previous: 1, at: now),
        _entry(1, 'Alice', previous: 2, at: now),
        _entry(3, 'Carol'),
      ], now: now);
      expect(
        text,
        'MUK Tennis Ladder standings (1/12/2026)\n'
        '\n1. Alice (up 1)'
        '\n2. Bob (down 1)'
        '\n3. Carol',
      );
    });

    test('limits the list and says how many more', () {
      final text = standingsShareText([
        for (var i = 1; i <= 12; i++) _entry(i, 'P$i'),
      ], now: now);
      expect(text, contains('10. P10'));
      expect(text, isNot(contains('11. P11')));
      expect(text, endsWith('…and 2 more players.'));
    });

    test('handles an empty ladder', () {
      expect(
        standingsShareText([], now: now),
        endsWith('No ranked players yet.'),
      );
    });
  });
}
