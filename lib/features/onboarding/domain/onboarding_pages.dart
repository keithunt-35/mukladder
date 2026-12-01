import 'package:flutter/material.dart';

/// One intro page. Wording only restates rules the app already enforces
/// (see RULES_TRACEABILITY.md); it adds no rules of its own.
class OnboardingPage {
  const OnboardingPage({
    required this.icon,
    required this.title,
    required this.points,
  });

  final IconData icon;
  final String title;
  final List<String> points;
}

const onboardingPages = <OnboardingPage>[
  OnboardingPage(
    icon: Icons.leaderboard_outlined,
    title: 'Climb the ladder',
    points: [
      'Every member holds a position on the Makerere tennis ladder.',
      'Challenge a player ranked up to four places above you.',
      'Beat them and you take their position.',
    ],
  ),
  OnboardingPage(
    icon: Icons.event_available_outlined,
    title: 'Challenge and play',
    points: [
      'Send challenges between 6:00 a.m. and 8:00 p.m.',
      'Pick a match day one to three days ahead.',
      'Your opponent accepts, declines or proposes another date.',
    ],
  ),
  OnboardingPage(
    icon: Icons.scoreboard_outlined,
    title: 'Report the score',
    points: [
      'Submit the score on match day before 8:00 p.m.',
      'Your opponent confirms it and the ladder updates for everyone.',
      'Winners wait two days before placing their next challenge.',
    ],
  ),
  OnboardingPage(
    icon: Icons.how_to_reg_outlined,
    title: 'Join the ladder',
    points: [
      'Create an account and verify your email.',
      'Request to join and pay the UGX 40,000 annual fee as the Admin '
          'instructs.',
      'The Admin verifies your payment and gives you a ladder position.',
    ],
  ),
];
