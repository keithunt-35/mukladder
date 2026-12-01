import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/features/ladder/domain/ranking_entry.dart';
import 'package:mukladder/features/ladder/domain/ranking_search.dart';
import 'package:mukladder/features/onboarding/application/onboarding_providers.dart';
import 'package:mukladder/features/onboarding/domain/onboarding_pages.dart';
import 'package:mukladder/features/onboarding/presentation/onboarding_screen.dart';
import 'package:mukladder/features/players/domain/player.dart';

class _Unseen extends OnboardingController {
  @override
  bool? build() => false;
}

RankingEntry _entry(int position, String name) => RankingEntry(
  position: position,
  player: Player(id: name, displayName: name),
);

void main() {
  group('filterRankingEntries', () {
    final ladder = [
      _entry(1, 'Nakato Ssenyonga'),
      _entry(2, 'Okello Brian'),
      _entry(3, 'Brian Kato'),
    ];

    test('empty query keeps everyone', () {
      expect(filterRankingEntries(ladder, '  '), ladder);
    });

    test('matches every word, ignoring case and order, keeping positions', () {
      expect(filterRankingEntries(ladder, 'BRIAN').map((e) => e.position), [
        2,
        3,
      ]);
      expect(
        filterRankingEntries(ladder, 'kato brian').single.player.displayName,
        'Brian Kato',
      );
      expect(filterRankingEntries(ladder, 'serena'), isEmpty);
    });
  });

  test('onboarding pages only restate enforced rules', () {
    final text = onboardingPages.expand((p) => p.points).join(' ');
    for (final rule in [
      'four places above',
      '6:00 a.m. and 8:00 p.m.',
      'one to three days ahead',
      'before 8:00 p.m.',
      'two days',
      'UGX 40,000',
    ]) {
      expect(text, contains(rule));
    }
  });

  testWidgets('first launch shows the intro until Get started', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [onboardingSeenProvider.overrideWith(_Unseen.new)],
        child: const MaterialApp(home: OnboardingGate(child: Text('The app'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Climb the ladder'), findsOneWidget);
    expect(find.text('The app'), findsNothing);

    for (var i = 1; i < onboardingPages.length; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Join the ladder'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('The app'), findsOneWidget);
  });

  testWidgets('Skip goes straight to the app', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [onboardingSeenProvider.overrideWith(_Unseen.new)],
        child: const MaterialApp(home: OnboardingGate(child: Text('The app'))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('The app'), findsOneWidget);
  });
}
