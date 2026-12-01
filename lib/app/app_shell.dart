import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/application/auth_providers.dart';
import '../l10n/generated/app_localizations.dart';
import 'platform/connectivity.dart';
import 'presentation/offline_banner.dart';

class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final strings = AppLocalizations.of(context);
    final offline = ref
        .watch(onlineStatusProvider)
        .maybeWhen(data: (online) => !online, orElse: () => false);
    final navigation = user == null
        ? null
        : NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: navigationShell.goBranch,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.leaderboard_outlined),
                selectedIcon: const Icon(Icons.leaderboard),
                label: strings.navLadder,
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person),
                label: strings.navProfile,
              ),
              NavigationDestination(
                icon: const Icon(Icons.sports_tennis_outlined),
                selectedIcon: const Icon(Icons.sports_tennis),
                label: strings.navChallenges,
              ),
              NavigationDestination(
                icon: const Icon(Icons.notifications_outlined),
                selectedIcon: const Icon(Icons.notifications),
                label: strings.navAlerts,
              ),
            ],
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
}
