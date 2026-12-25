import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/application/auth_providers.dart';
import '../features/auth/domain/app_user.dart';
import '../features/challenges/application/challenge_providers.dart';
import '../features/challenges/domain/challenge.dart';
import '../features/challenges/presentation/challenge_sections.dart';
import '../features/notifications/application/notification_providers.dart';
import '../features/results/application/result_providers.dart';
import '../features/results/domain/match_result.dart';
import '../l10n/generated/app_localizations.dart';
import 'platform/connectivity.dart';
import 'presentation/offline_banner.dart';

/// Tab order, following the most common task first and the account last:
/// Ladder, Challenges, Alerts, Profile. Keep in step with the router
/// branches in app.dart.
class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final strings = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final offline = ref
        .watch(onlineStatusProvider)
        .maybeWhen(data: (online) => !online, orElse: () => false);
    final actionCount = _challengeActionCount(ref, user);
    final unreadAlerts = ref
        .watch(notificationsProvider)
        .maybeWhen(
          data: (snapshot) =>
              snapshot.notifications.where((item) => !item.isRead).length,
          orElse: () => 0,
        );

    Widget badged(IconData icon, int count) => Badge(
      isLabelVisible: count > 0,
      label: Text(count > 9 ? '9+' : '$count'),
      child: Icon(icon),
    );

    final navigation = user == null
        ? null
        : DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.outlineVariant)),
            ),
            child: NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: (index) => navigationShell.goBranch(
                index,
                // Tapping the current tab again returns to its first page.
                initialLocation: index == navigationShell.currentIndex,
              ),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.leaderboard_outlined),
                  selectedIcon: const Icon(Icons.leaderboard_rounded),
                  label: strings.navLadder,
                ),
                NavigationDestination(
                  icon: badged(Icons.sports_tennis_outlined, actionCount),
                  selectedIcon: badged(Icons.sports_tennis, actionCount),
                  label: strings.navChallenges,
                  tooltip: actionCount > 0
                      ? '${strings.navChallenges}, $actionCount to do'
                      : null,
                ),
                NavigationDestination(
                  icon: badged(Icons.notifications_outlined, unreadAlerts),
                  selectedIcon: badged(
                    Icons.notifications_rounded,
                    unreadAlerts,
                  ),
                  label: strings.navAlerts,
                  tooltip: unreadAlerts > 0
                      ? '${strings.navAlerts}, $unreadAlerts unread'
                      : null,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.person_outline_rounded),
                  selectedIcon: const Icon(Icons.person_rounded),
                  label: strings.navProfile,
                ),
              ],
            ),
          );
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: !offline
          ? navigation
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const OfflineBanner(),
                navigation ?? const SafeArea(top: false, child: SizedBox()),
              ],
            ),
    );
  }

  /// Challenges waiting for the signed-in player: replies, dates to
  /// review, scores to submit or confirm. Approved players only, because
  /// pending players cannot read challenges.
  static int _challengeActionCount(WidgetRef ref, AppUser? user) {
    if (user == null ||
        user.role != AppRole.player ||
        !user.registrationApproved) {
      return 0;
    }
    final challenges = ref
        .watch(challengesProvider)
        .maybeWhen(data: (items) => items, orElse: () => const <Challenge>[]);
    if (challenges.isEmpty) {
      return 0;
    }
    final results = ref
        .watch(resultsProvider)
        .maybeWhen(data: (items) => items, orElse: () => const <MatchResult>[]);
    final now = DateTime.now();
    var count = 0;
    for (final challenge in challenges) {
      if (challenge.challengerId != user.id &&
          challenge.challengedId != user.id) {
        continue;
      }
      MatchResult? result;
      for (final item in results) {
        if (item.challengeId == challenge.id) {
          result = item;
          break;
        }
      }
      if (challengeSectionFor(
            challenge: challenge,
            result: result,
            viewerId: user.id,
            now: now,
          ) ==
          ChallengeSection.actionNeeded) {
        count++;
      }
    }
    return count;
  }
}
