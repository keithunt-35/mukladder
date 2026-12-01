import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/features/exports/domain/csv_export.dart';
import 'package:mukladder/features/ladder/domain/ranking_entry.dart';
import 'package:mukladder/features/players/domain/player.dart';

void main() {
  final now = DateTime(2026, 12, 1, 9, 5);

  group('encodeCsv', () {
    CsvTable table(List<List<Object?>> rows) =>
        CsvTable(fileName: 'x.csv', header: const ['A', 'B'], rows: rows);

    test('quotes commas, quotes and line breaks; uses CRLF', () {
      expect(
        encodeCsv(
          table([
            ['Okello, Jr.', 'Said "hi"'],
            ['Line\nbreak', null],
          ]),
        ),
        'A,B\r\n"Okello, Jr.","Said ""hi"""\r\n"Line\nbreak",\r\n',
      );
    });

    test('neutralises spreadsheet formulas but not negative numbers', () {
      expect(
        encodeCsv(
          table([
            ['=HYPERLINK("x")', '+256'],
            ['@cmd', -3],
          ]),
        ),
        'A,B\r\n"\'=HYPERLINK(""x"")",\'+256\r\n\'@cmd,-3\r\n',
      );
    });

    test('formats dates in local time and adds a UTF-8 BOM', () {
      final t = table([
        [DateTime(2026, 11, 4, 7, 30), 'Nakato Ssenyonga'],
      ]);
      expect(encodeCsv(t), contains('2026-11-04 07:30,Nakato Ssenyonga'));
      expect(t.toBytes().take(3), [0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(t.toBytes().skip(3).toList()), encodeCsv(t));
    });
  });

  test('standings export is sorted by position and dated', () {
    final t = standingsCsv([
      RankingEntry(
        position: 2,
        player: const Player(
          id: 'b',
          displayName: 'Bob',
          paymentStatus: PaymentStatus.paid,
        ),
        previousPosition: 1,
      ),
      const RankingEntry(
        position: 1,
        player: Player(id: 'a', displayName: 'Ann'),
      ),
    ], now: now);
    expect(t.fileName, 'mukladder-standings-2026-12-01.csv');
    expect(t.rows.map((r) => r[1]), ['Ann', 'Bob']);
    expect(t.rows[1], [2, 'Bob', 1, 'Paid', null]);
  });

  test('members export is alphabetical and keeps blank positions', () {
    MemberExportRow m(String name, {int? position}) => MemberExportRow(
      name: name,
      email: '$name@example.test',
      role: 'player',
      registrationStatus: 'approved',
      joinRequestStatus: 'approved',
      paymentStatus: 'paid',
      position: position,
    );
    final t = membersCsv([m('zed', position: 3), m('Amy')], now: now);
    expect(t.rows.map((r) => r.first), ['Amy', 'zed']);
    expect(t.rows.first.last, isNull);
    expect(t.header, contains('Payment reference'));
  });

  test('matches export lists newest challenges first', () {
    MatchExportRow m(int day) => MatchExportRow(
      createdAt: DateTime(2026, 11, day),
      challenger: 'A',
      challenged: 'B',
      type: 'Normal',
      status: 'completed',
      score: '6-4, 6-3',
      resultStatus: 'confirmed',
      winner: 'A',
    );
    final t = matchesCsv([m(1), m(9)], now: now);
    expect(t.rows.map((r) => r.first), [
      DateTime(2026, 11, 9),
      DateTime(2026, 11, 1),
    ]);
    expect(t.header, contains('Score (challenger first)'));
  });
}
