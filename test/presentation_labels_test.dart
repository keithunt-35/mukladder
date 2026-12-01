import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/app/presentation/date_labels.dart';
import 'package:mukladder/app/presentation/status_labels.dart';
import 'package:mukladder/features/challenges/domain/challenge.dart';
import 'package:mukladder/features/results/domain/match_result.dart';

void main() {
  final now = DateTime(2026, 11, 5, 15, 30); // Thursday

  group('friendlyDay', () {
    test('uses relative words near today', () {
      expect(friendlyDay(DateTime(2026, 11, 5, 8), now: now), 'Today');
      expect(friendlyDay(DateTime(2026, 11, 6), now: now), 'Tomorrow');
      expect(friendlyDay(DateTime(2026, 11, 4, 23), now: now), 'Yesterday');
    });

    test('uses weekday and month otherwise, with year only if different', () {
      expect(friendlyDay(DateTime(2026, 11, 8), now: now), 'Sun 8 Nov');
      expect(friendlyDay(DateTime(2025, 12, 1), now: now), 'Mon 1 Dec 2025');
    });
  });

  test('friendlyTime uses a 12-hour clock', () {
    expect(friendlyTime(DateTime(2026, 1, 1, 0, 5)), '12:05 am');
    expect(friendlyTime(DateTime(2026, 1, 1, 12)), '12:00 pm');
    expect(friendlyTime(DateTime(2026, 1, 1, 16, 9)), '4:09 pm');
  });

  test('friendlyAgo shortens recent times', () {
    expect(friendlyAgo(now, now: now), 'Just now');
    expect(friendlyAgo(DateTime(2026, 11, 5, 15, 10), now: now), '20 min ago');
    expect(friendlyAgo(DateTime(2026, 11, 5, 12), now: now), '3 h ago');
    expect(friendlyAgo(DateTime(2026, 11, 4, 20), now: now), 'Yesterday');
  });

  test('challenge labels depend on who must act', () {
    expect(
      challengeStatusLabel(ChallengeStatus.pending, isIncoming: true).text,
      'Waiting for you',
    );
    expect(
      challengeStatusLabel(ChallengeStatus.pending, isIncoming: false).text,
      'Awaiting reply',
    );
    for (final status in ChallengeStatus.values) {
      final label = challengeStatusLabel(status, isIncoming: true).text;
      expect(label, isNot(status.name));
    }
  });

  test('result labels depend on who submitted', () {
    expect(
      resultStatusLabel(ResultStatus.submitted, submittedByViewer: false).text,
      'Confirm result',
    );
    expect(
      resultStatusLabel(ResultStatus.submitted, submittedByViewer: true).text,
      'Awaiting confirmation',
    );
  });
}
