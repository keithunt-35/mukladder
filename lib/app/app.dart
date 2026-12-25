import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/admin/presentation/admin_screen.dart';
import '../features/admin/presentation/treasurer_screen.dart';
import '../features/auth/application/auth_providers.dart';
import '../features/challenges/presentation/challenges_screen.dart';
import '../features/invites/domain/join_link.dart';
import '../features/invites/presentation/join_screen.dart';
import '../features/ladder/presentation/ladder_screen.dart';
import '../features/notifications/application/notification_providers.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/players/presentation/player_profile_screen.dart';
import '../features/players/presentation/profile_screen.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_shell.dart';
import 'localization/app_locale.dart';
import 'theme/app_theme.dart';

class MukladderApp extends ConsumerStatefulWidget {
  const MukladderApp({super.key});

  @override
  ConsumerState<MukladderApp> createState() => _MukladderAppState();
}

class _MukladderAppState extends ConsumerState<MukladderApp>
    with WidgetsBindingObserver {
  Timer? _activityTimer;
  String? _activityUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startActivityTracking();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startActivityTracking();
    } else {
      _activityTimer?.cancel();
      _activityTimer = null;
    }
  }

  void _startActivityTracking() {
    _activityTimer?.cancel();
    unawaited(_recordActivity());
    _activityTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => unawaited(_recordActivity()),
    );
  }

  Future<void> _recordActivity() async {
    try {
      await ref.read(authServiceProvider).recordActivity();
    } on FirebaseException catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          context: ErrorDescription('while recording player activity'),
        ),
      );
    }
  }

  Future<void> _registerPushToken(String userId) async {
    try {
      await ref.read(pushTokenRepositoryProvider).register(userId);
    } catch (error) {
      // Push is optional: the in-app notification list still works.
      debugPrint('Push token registration skipped: $error');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activityTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (_, next) {
      next.whenData((user) {
        if (user == null) {
          _activityUserId = null;
        } else if (_activityUserId != user.id) {
          _activityUserId = user.id;
          unawaited(_recordActivity());
          unawaited(_registerPushToken(user.id));
        }
      });
    });
    return MaterialApp.router(
      title: 'MUKLadder',
      debugShowCheckedModeBanner: false,
      locale: ref.watch(appLocaleProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        ...fallbackLocalizationDelegates,
      ],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: _router,
      builder: (context, child) =>
          OnboardingGate(child: child ?? const SizedBox.shrink()),
    );
  }
}

final GoRouter _router = GoRouter(
  initialLocation: '/ladder',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppShell(navigationShell: navigationShell);
      },
      // Same order as the tabs in AppShell.
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/ladder',
              builder: (context, state) => const LadderScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/challenges',
              builder: (context, state) => const ChallengesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/notifications',
              builder: (context, state) => const NotificationsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(path: '/admin', builder: (context, state) => const AdminScreen()),
    GoRoute(path: joinPath, builder: (context, state) => const JoinScreen()),
    GoRoute(
      path: '/players/:playerId',
      builder: (context, state) =>
          PlayerProfileScreen(playerId: state.pathParameters['playerId']!),
    ),
    GoRoute(
      path: '/treasurer',
      builder: (context, state) => const TreasurerScreen(),
    ),
  ],
);
