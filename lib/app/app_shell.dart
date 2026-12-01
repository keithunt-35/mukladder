import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/application/auth_providers.dart';
import 'platform/connectivity.dart';
import 'presentation/offline_banner.dart';

class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final offline = ref
        .watch(onlineStatusProvider)
        .maybeWhen(data: (online) => !online, orElse: () => false);
    final navigation = user == null
        ? null
        : NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: navigationShell.goBranch,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.leaderboard_outlined),
                selectedIcon: Icon(Icons.leaderboard),
                label: 'Ladder',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile',
              ),
              NavigationDestination(
                icon: Icon(Icons.sports_tennis_outlined),
                selectedIcon: Icon(Icons.sports_tennis),
                label: 'Challenges',
              ),
              NavigationDestination(
                icon: Icon(Icons.notifications_outlined),
                selectedIcon: Icon(Icons.notifications),
                label: 'Alerts',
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
