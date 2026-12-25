import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:mukladder/app/app.dart';
import 'package:mukladder/features/disputes/application/dispute_providers.dart';
import 'package:mukladder/features/disputes/data/dispute_repository.dart';
import 'package:mukladder/app/presentation/date_labels.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:mukladder/features/players/application/ranking_history_providers.dart';
import 'package:mukladder/features/players/data/ranking_history_repository.dart';
import 'package:mukladder/features/players/domain/ranking_history_point.dart';
import 'package:mukladder/app/platform/connectivity.dart';
import 'package:mukladder/app/platform/device_actions.dart';
import 'package:mukladder/features/challenges/domain/match_calendar_entry.dart';
import 'package:mukladder/features/admin/presentation/admin_screen.dart';
import 'package:mukladder/features/auth/presentation/auth_screen.dart';
import 'package:mukladder/features/ladder/presentation/ladder_screen.dart';
import 'package:mukladder/app/app_brand.dart';
import 'package:mukladder/features/admin/application/admin_overview_provider.dart';
import 'package:mukladder/features/admin/application/admin_notification_providers.dart';
import 'package:mukladder/features/admin/application/admin_registration_providers.dart';
import 'package:mukladder/features/admin/domain/admin_player_points.dart';
import 'package:mukladder/features/admin/domain/admin_overview.dart';
import 'package:mukladder/features/admin/domain/pending_registration.dart';
import 'package:mukladder/features/auth/application/auth_providers.dart';
import 'package:mukladder/features/auth/data/demo_auth_service.dart';
import 'package:mukladder/features/auth/domain/app_user.dart';
import 'package:mukladder/features/membership/application/membership_providers.dart';
import 'package:mukladder/features/membership/data/membership_application_repository.dart';
import 'package:mukladder/features/challenges/application/challenge_providers.dart';
import 'package:mukladder/features/challenges/data/in_memory_challenge_repository.dart';
import 'package:mukladder/features/challenges/domain/challenge.dart';
import 'package:mukladder/features/ladder/application/ranking_providers.dart';
import 'package:mukladder/features/ladder/domain/ranking_entry.dart';
import 'package:mukladder/features/notifications/application/notification_providers.dart';
import 'package:mukladder/features/notifications/data/in_memory_notification_repository.dart';
import 'package:mukladder/features/players/domain/player.dart';
import 'package:mukladder/features/players/presentation/player_avatar.dart';
import 'package:mukladder/features/results/application/result_providers.dart';
import 'package:mukladder/features/results/data/in_memory_result_repository.dart';
import 'package:mukladder/features/results/domain/player_match_history_entry.dart';
import 'package:mukladder/features/results/domain/match_result.dart';
import 'package:mukladder/features/notifications/domain/notification.dart';

void main() {
  testWidgets('shows the branded live ladder', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    expect(find.text('MUKLadder'), findsOneWidget);
    expect(find.text('MAKERERE UNIVERSITY'), findsOneWidget);
    expect(find.text('Tugume Keith'), findsNWidgets(2));
    expect(find.text('Current standings'), findsOneWidget);
    expect(find.text('Opponent'), findsOneWidget);
    expect(find.byType(AppBrandMark), findsNWidgets(2));
    final brandImage = tester.widget<Image>(
      find.descendant(
        of: find.byType(AppBrandMark).first,
        matching: find.byType(Image),
      ),
    );
    expect(brandImage.image, isA<AssetImage>());
    expect((brandImage.image as AssetImage).assetName, appBrandAssetPath);
    expect(find.byType(Banner), findsNothing);
  });

  testWidgets('ladder and challenges lay out at 200% text size', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: _testApp(challenges: [_incomingChallenge]),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Challenges').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Needs your action · 1'), findsOneWidget);

    // The router is app-wide; return to the Ladder for later tests.
    await tester.tap(find.text('Ladder').last);
    await tester.pumpAndSettle();
  });

  testWidgets('shows the player dashboard while registration is pending', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp(registrationApproved: false));
    await tester.pumpAndSettle();

    expect(find.text('Player dashboard'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('MAKERERE UNIVERSITY'),
      300,
      scrollable: find.descendant(
        of: find.byType(LadderScreen),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('MAKERERE UNIVERSITY'), findsOneWidget);
    expect(find.text('Join the MUKLadder'), findsOneWidget);
    expect(find.text('Join Ladder'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Member standings are for approved players'),
      300,
      scrollable: find.descendant(
        of: find.byType(LadderScreen),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      find.text('Member standings are for approved players'),
      findsOneWidget,
    );
    expect(find.text('Current standings'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('player can request to join and report an external payment', (
    tester,
  ) async {
    final membershipRepository = _MembershipApplicationRepositoryFake();
    await tester.pumpWidget(
      _testApp(
        registrationApproved: false,
        membershipRepository: membershipRepository,
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Join Ladder'),
      300,
      scrollable: find.descendant(
        of: find.byType(LadderScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Join Ladder'));
    await tester.pumpAndSettle();
    expect(membershipRepository.joinRequestCount, 1);
    expect(find.text('Membership request sent to the Admin.'), findsOneWidget);
    expect(find.textContaining('will not charge you'), findsOneWidget);

    await tester.pumpWidget(
      _testApp(
        registrationApproved: false,
        joinRequestStatus: 'requested',
        membershipRepository: membershipRepository,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('I’ve paid — submit reference'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'MTN-123456');
    await tester.drag(
      find.descendant(
        of: find.byType(LadderScreen),
        matching: find.byType(ListView),
      ),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('I’ve paid — submit reference').first);
    await tester.pumpAndSettle();
    expect(membershipRepository.paymentReferences, ['MTN-123456']);
  });

  testWidgets('an unverified player must verify their email before joining', (
    tester,
  ) async {
    final auth = _UnverifiedAuthService();
    final membershipRepository = _MembershipApplicationRepositoryFake();
    await tester.pumpWidget(
      _testApp(
        currentUserId: 'unverified-player',
        registrationApproved: false,
        membershipRepository: membershipRepository,
        authService: auth,
      ),
    );
    await tester.pumpAndSettle();
    final ladderScroll = find.descendant(
      of: find.byType(LadderScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Verify your email to join'),
      300,
      scrollable: ladderScroll,
    );
    expect(find.text('Join Ladder'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('I’ve verified'),
      100,
      scrollable: ladderScroll,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resend email'));
    await tester.pumpAndSettle();
    expect(auth.verificationEmailsSent, 1);

    await tester.tap(find.text('I’ve verified'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not verified yet'), findsOneWidget);

    auth.verified = true;
    await tester.tap(find.text('I’ve verified'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Join Ladder'),
      300,
      scrollable: ladderScroll,
    );
    expect(find.text('Verify your email to join'), findsNothing);
  });

  testWidgets('player waits for Admin verification after reporting payment', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testApp(
        registrationApproved: false,
        joinRequestStatus: 'paymentReported',
        paymentReference: 'MTN-123456',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Payment submitted for verification'), findsOneWidget);
    expect(find.textContaining('MTN-123456'), findsOneWidget);
    expect(find.text('I’ve paid — submit reference'), findsNothing);
  });

  testWidgets('login lets users choose an expected account role', (
    tester,
  ) async {
    final service = _PlayerOnlyAuthService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWith((ref) => service)],
        child: const MaterialApp(home: AuthScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Player'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('Treasurer'), findsOneWidget);

    await tester.tap(find.text('Admin'));
    await tester.enterText(find.byType(TextField).at(0), 'admin@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.scrollUntilVisible(
      find.text('Sign in'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('This account is registered as Player'),
      findsOneWidget,
    );
    expect(service.signOutCalls, 1);
  });

  testWidgets('successful player signup opens the player dashboard', (
    tester,
  ) async {
    final service = _SuccessfulRegistrationAuthService();
    final router = GoRouter(
      initialLocation: '/signup',
      routes: [
        GoRoute(
          path: '/signup',
          builder: (context, state) => const AuthScreen(),
        ),
        GoRoute(
          path: '/ladder',
          builder: (context, state) =>
              const Scaffold(body: Text('Player dashboard')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWith((ref) => service)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final createAccountToggle = find.text('New player? Create an account');
    await _scrollToSignupControl(tester, createAccountToggle);
    await tester.tap(createAccountToggle);
    await tester.pumpAndSettle();
    for (final (index, value) in [
      (0, 'New Player'),
      (1, 'new@example.com'),
      (2, 'password123'),
    ]) {
      final field = find.byType(TextField).at(index);
      await _scrollToSignupControl(tester, field);
      await tester.enterText(field, value);
    }
    final submitButton = find.text('Create account');
    await _scrollToSignupControl(tester, submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(service.registerCalls, 1);
    expect(find.text('Player dashboard'), findsOneWidget);
    router.dispose();
  });

  testWidgets('Admin sign-in opens the Admin dashboard', (tester) async {
    final router = GoRouter(
      initialLocation: '/signup',
      routes: [
        GoRoute(
          path: '/signup',
          builder: (context, state) => const AuthScreen(),
        ),
        GoRoute(
          path: '/admin',
          builder: (context, state) =>
              const Scaffold(body: Text('Admin dashboard')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWith((ref) => _AdminAuthService()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Admin'));
    await tester.enterText(find.byType(TextField).at(0), 'admin@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.scrollUntilVisible(
      find.text('Sign in'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Admin dashboard'), findsOneWidget);
    router.dispose();
  });

  testWidgets('explains when Firebase email signup is disabled', (
    tester,
  ) async {
    await _expectSignupError(
      tester,
      FirebaseAuthException(code: 'operation-not-allowed'),
      'Email/Password sign-up is not enabled for Firebase project',
    );
    expect(find.textContaining('enable Email/Password'), findsOneWidget);
  });

  testWidgets('recognizes Firebase configuration missing in unknown error', (
    tester,
  ) async {
    await _expectSignupError(
      tester,
      FirebaseAuthException(
        code: 'unknown',
        message: 'An internal error has occurred. [ CONFIGURATION_NOT_FOUND ]',
      ),
      'Firebase Authentication is not fully configured',
    );
    expect(
      find.textContaining('Confirm the Android app is registered'),
      findsOneWidget,
    );
  });

  testWidgets('explains when Firestore blocks saving a new profile', (
    tester,
  ) async {
    await _expectSignupError(
      tester,
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      'Firestore blocked saving the player profile',
    );
    expect(
      find.textContaining('Publish the current firestore.rules'),
      findsOneWidget,
    );
  });

  testWidgets('renders ladder changes emitted by Firestore stream', (
    tester,
  ) async {
    final controller = StreamController<List<RankingEntry>>();
    await tester.pumpWidget(_testApp(rankingStream: controller.stream));
    await tester.pump();

    expect(find.bySemanticsLabel('Loading standings'), findsOneWidget);

    controller.add(_rankingEntries);
    await tester.pumpAndSettle();
    expect(find.text('Opponent'), findsOneWidget);

    final updated = [_rankingEntries[1], _rankingEntries[0]]
        .asMap()
        .entries
        .map(
          (item) =>
              RankingEntry(player: item.value.player, position: item.key + 1),
        )
        .toList();
    controller.add(updated);
    await tester.pumpAndSettle();
    expect(find.text('#1'), findsOneWidget);

    await controller.close();
  });

  testWidgets('shows an empty state when ranking has no entries', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testApp(rankingStream: Stream.value(const <RankingEntry>[])),
    );
    await tester.pumpAndSettle();

    expect(find.text('No ranking data yet'), findsOneWidget);
  });

  testWidgets('shows ranking errors with a retry action', (tester) async {
    await tester.pumpWidget(
      _testApp(rankingStream: Stream.error(StateError('temporary failure'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Unable to load ranking'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('opens a Normal challenge request from the ladder', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byTooltip('Challenge Opponent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Normal challenge'));
    await tester.pumpAndSettle();

    expect(find.text('Create Normal challenge?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('navigates to the signed-in profile', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Tugume Keith'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Signed in with your MUKLadder account.'),
      200,
    );
    expect(find.text('Signed in with your MUKLadder account.'), findsOneWidget);
  });

  testWidgets('shows profile photos on ladder and player profile', (
    tester,
  ) async {
    const photoUrl = 'https://example.com/player.jpg';
    await tester.pumpWidget(
      _testApp(profilePhotoUrl: photoUrl, rankingPhotoUrl: photoUrl),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (widget) => widget is PlayerAvatar && widget.photoUrl == photoUrl,
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) => widget is PlayerAvatar && widget.photoUrl == photoUrl,
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows match scores and opponents in player profile', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testApp(
        matchHistory: [
          PlayerMatchHistoryEntry(
            challengeId: 'challenge-history',
            opponentName: 'Opponent',
            score: '6-4, 6-3',
            status: ResultStatus.confirmed,
            challengeType: ChallengeType.normal,
            playedAt: DateTime(2026, 11, 4),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('vs Opponent'), 200);
    expect(find.text('Match history'), findsOneWidget);
    expect(find.text('vs Opponent'), findsOneWidget);
    expect(
      find.text(
        'Score: 6-4, 6-3 · Confirmed · ${friendlyDay(DateTime(2026, 11, 4))}',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows the player record, head-to-head and ranking chart', (
    tester,
  ) async {
    PlayerMatchHistoryEntry match(String id, bool won, DateTime at) =>
        PlayerMatchHistoryEntry(
          challengeId: id,
          opponentId: 'player-2',
          opponentName: 'Ahimbisibwe Kevin',
          score: won ? '6-4, 6-3' : '3-6, 4-6',
          status: ResultStatus.confirmed,
          challengeType: ChallengeType.normal,
          playedAt: at,
          viewerWon: won,
        );
    await tester.pumpWidget(
      _testApp(
        matchHistory: [
          match('m1', false, DateTime(2026, 11, 1)),
          match('m2', true, DateTime(2026, 11, 8)),
          match('m3', true, DateTime(2026, 11, 15)),
        ],
        rankingHistory: [
          RankingHistoryPoint(
            position: 5,
            reason: RankingChangeReason.joined,
            at: DateTime(2026, 10, 20),
          ),
          RankingHistoryPoint(
            position: 3,
            previousPosition: 5,
            reason: RankingChangeReason.match,
            at: DateTime(2026, 11, 15),
          ),
        ],
      ),
    );
    final semantics = tester.ensureSemantics();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Your record'), findsOneWidget);
    final record = tester.getSemantics(find.text('Played')).label;
    expect(record, contains('Played: 3'));
    expect(record, contains('Won: 2'));
    expect(record, contains('Lost: 1'));
    expect(record, contains('Streak: W2'));
    expect(find.text('Win rate 67% from confirmed matches.'), findsOneWidget);
    expect(find.text('2–1'), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(LineChart), 200);
    expect(find.text('Ranking history'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    semantics.dispose();

    await tester.tap(find.text('Ladder').last);
    await tester.pumpAndSettle();
  });

  testWidgets('accepts an incoming challenge', (tester) async {
    await tester.pumpWidget(_testApp(challenges: [_incomingChallenge]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Challenges').last);
    await tester.pumpAndSettle();

    expect(find.text('Incoming Normal challenge'), findsOneWidget);
    await _tapVisible(tester, find.text('Accept'));
    await tester.pumpAndSettle();

    expect(find.text('Challenge accepted.'), findsOneWidget);
  });

  testWidgets('submits and confirms an accepted match result', (tester) async {
    final challengeRepository = InMemoryChallengeRepository(
      challenges: [_acceptedChallenge],
    );
    final resultRepository = InMemoryResultRepository(
      challengeRepository: challengeRepository,
    );
    await tester.pumpWidget(
      _testApp(
        currentUserId: 'demo-player-1',
        challengeRepository: challengeRepository,
        resultRepository: resultRepository,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Challenges').last);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Submit result'));
    await tester.pumpAndSettle();

    final games = find.byType(TextField);
    await tester.enterText(games.at(0), '4');
    await tester.enterText(games.at(1), '6');
    await tester.enterText(games.at(2), '3');
    await tester.enterText(games.at(3), '6');
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(find.text('Result: 4-6, 3-6'), findsOneWidget);
    expect(find.text('Awaiting confirmation'), findsOneWidget);
    await tester.pumpWidget(
      _testApp(
        currentUserId: 'player-2',
        challengeRepository: challengeRepository,
        resultRepository: resultRepository,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Challenges').last);
    await tester.pumpAndSettle();
    expect(find.text('Confirm result'), findsOneWidget);

    await _tapVisible(tester, find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('Result: 4-6, 3-6'), findsOneWidget);
    expect(find.text('Confirmed'), findsOneWidget);
  });

  testWidgets('shows an offline banner only without a connection', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();
    expect(find.textContaining("You're offline"), findsNothing);

    await tester.pumpWidget(_testApp(currentUserId: 'offline', online: false));
    await tester.pumpAndSettle();
    expect(find.textContaining("You're offline"), findsOneWidget);
    expect(find.text('Ladder'), findsWidgets);
  });

  testWidgets('switches the menus to Kiswahili from the profile', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp(currentUserId: 'language-user'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Language'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiswahili'));
    await tester.pumpAndSettle();

    expect(find.text('Ngazi'), findsOneWidget);
    expect(find.text('Wasifu'), findsOneWidget);
    expect(find.text('Toka'), findsOneWidget);

    await tester.tap(find.text('Ngazi'));
    await tester.pumpAndSettle();
  });

  testWidgets('deletes the account only after typing DELETE', (tester) async {
    final auth = _DeletingAuthService();
    await tester.pumpWidget(
      _testApp(currentUserId: 'deleting-user', authService: auth),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Delete account'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();

    expect(find.text('Delete your account?'), findsOneWidget);
    final confirm = find.widgetWithText(FilledButton, 'Delete account');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'delete');
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(auth.deleted, isTrue);
    expect(find.text('Your account has been deleted.'), findsOneWidget);

    await tester.tap(find.text('Ladder').last);
    await tester.pumpAndSettle();
  });

  testWidgets('opens another player\'s profile from the ladder', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testApp(
        currentUserId: 'directory-viewer',
        matchHistory: [
          PlayerMatchHistoryEntry(
            challengeId: 'h1',
            opponentId: 'player-2',
            opponentName: 'Opponent',
            score: '6-4, 6-3',
            status: ResultStatus.confirmed,
            challengeType: ChallengeType.normal,
            playedAt: DateTime(2026, 11, 20),
            viewerWon: true,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ladder').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Opponent'));
    await tester.pumpAndSettle();

    expect(find.text('Player'), findsOneWidget);
    expect(find.textContaining('#1 ·'), findsOneWidget);
    expect(find.text('You vs this player'), findsOneWidget);
    expect(find.text('You won 1, lost 0'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Current standings'), findsOneWidget);
  });

  testWidgets('searches the ladder by name', (tester) async {
    await tester.pumpWidget(_testApp(currentUserId: 'search-viewer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ladder').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Search players'),
      'opp',
    );
    await tester.pumpAndSettle();
    expect(find.text('Opponent'), findsOneWidget);
    expect(find.text('Tugume Keith'), findsOneWidget); // hero card only

    await tester.enterText(find.widgetWithText(TextField, 'opp'), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No players match "zzz"'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Opponent'), findsOneWidget);
  });

  testWidgets('shares the standings as text', (tester) async {
    final actions = _FakeDeviceActions();
    await tester.pumpWidget(_testApp(deviceActions: actions));
    await tester.pumpAndSettle();
    // The router is app-wide; earlier tests may leave another tab open.
    await tester.tap(find.text('Ladder').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Share standings'));
    await tester.pump();

    expect(actions.sharedTexts, hasLength(1));
    expect(
      actions.sharedTexts.single,
      startsWith('MUK Tennis Ladder standings'),
    );
    expect(actions.sharedTexts.single, contains('1. '));
  });

  testWidgets('adds an accepted match to the calendar', (tester) async {
    final actions = _FakeDeviceActions();
    await tester.pumpWidget(
      _testApp(
        challenges: [
          Challenge(
            id: 'challenge-dated',
            challengerId: 'demo-player-1',
            challengedId: 'player-2',
            type: ChallengeType.normal,
            status: ChallengeStatus.accepted,
            createdAt: DateTime.now(),
            proposedDate: DateTime.now().add(const Duration(days: 2)),
          ),
        ],
        deviceActions: actions,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Challenges').last);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('Add to calendar'));
    await tester.pump();

    expect(actions.calendarEntries, hasLength(1));
    expect(
      actions.calendarEntries.single.title,
      startsWith('Tennis ladder match vs'),
    );

    await tester.tap(find.text('Ladder').last);
    await tester.pumpAndSettle();
  });

  testWidgets('opens the role-protected admin overview', (tester) async {
    await tester.pumpWidget(
      _testApp(
        role: AppRole.admin,
        adminOverview: const AdminOverview(
          totalPlayers: 24,
          activePlayers: 22,
          pendingChallenges: 3,
          unresolvedResults: 1,
          auditEvents: 8,
          paymentsToVerify: 2,
          matchesThisWeek: 5,
        ),
        playerPoints: const [
          AdminPlayerPoints(
            playerId: 'player-1',
            displayName: 'Player One',
            totalPoints: 15,
            active: true,
            registrationStatus: 'approved',
          ),
          AdminPlayerPoints(
            playerId: 'player-2',
            displayName: 'Player Two',
            totalPoints: 0,
            active: true,
            registrationStatus: 'approved',
          ),
        ],
        pendingRegistrations: const [
          PendingRegistration(
            userId: 'player-3',
            displayName: 'New Member',
            email: 'new@example.com',
            createdAt: null,
            joinRequestStatus: 'paymentReported',
            paymentReference: 'MTN-123456',
          ),
        ],
        adminNotifications: [
          AppNotification(
            id: 'notice-1',
            title: 'New ladder membership request',
            body: 'New Member wants to join. Review this player in the Admin workspace.',
            createdAt: DateTime.utc(2026, 11, 6),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Open admin workspace'), 300);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open admin workspace'));
    await tester.pumpAndSettle();

    final adminScrollable = find.descendant(
      of: find.byType(AdminScreen),
      matching: find.byType(Scrollable),
    );
    expect(find.text('Tournament operations'), findsOneWidget);
    // Key numbers come first on the dashboard.
    expect(find.text('Active players'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);
    expect(find.text('of 24 registered'), findsOneWidget);
    expect(find.text('Payments to verify'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Matches this week'),
      300,
      scrollable: adminScrollable,
    );
    expect(find.text('Matches this week'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Pending challenges'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    // Then the queues that need the Admin's attention.
    await tester.scrollUntilVisible(
      find.text('Membership alerts'),
      300,
      scrollable: adminScrollable,
    );
    expect(find.text('New ladder membership request'), findsOneWidget);
    expect(
      find.textContaining('Review this player in the Admin workspace'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Pending registrations'),
      300,
      scrollable: adminScrollable,
    );
    expect(find.text('Pending registrations'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('New Member'),
      300,
      scrollable: adminScrollable,
    );
    expect(find.text('Review'), findsOneWidget);
    expect(find.textContaining('MTN-123456'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Player points'),
      300,
      scrollable: adminScrollable,
    );
    expect(find.text('Player points'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Player One'),
      300,
      scrollable: adminScrollable,
    );
    expect(find.text('Player One'), findsOneWidget);
    expect(find.text('15 pts'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Player Two'),
      300,
      scrollable: adminScrollable,
    );
    expect(find.text('Player Two'), findsOneWidget);
    expect(find.text('0 pts'), findsOneWidget);
    expect(find.text('Add points'), findsNWidgets(2));
  });
}

Widget _testApp({
  AppRole role = AppRole.player,
  String currentUserId = 'demo-player-1',
  bool registrationApproved = true,
  String? joinRequestStatus,
  String? paymentReference,
  String? profilePhotoUrl,
  String? rankingPhotoUrl,
  Iterable<Challenge> challenges = const [],
  InMemoryChallengeRepository? challengeRepository,
  InMemoryResultRepository? resultRepository,
  Stream<List<RankingEntry>>? rankingStream,
  AdminOverview? adminOverview,
  List<AdminPlayerPoints> playerPoints = const [],
  List<PendingRegistration> pendingRegistrations = const [],
  List<AppNotification> adminNotifications = const [],
  MembershipApplicationRepository? membershipRepository,
  List<PlayerMatchHistoryEntry> matchHistory = const [],
  List<RankingHistoryPoint> rankingHistory = const [],
  DeviceActions? deviceActions,
  bool online = true,
  DemoAuthService? authService,
}) {
  final challengeRepo =
      challengeRepository ??
      InMemoryChallengeRepository(challenges: challenges);
  final resultsRepo =
      resultRepository ??
      InMemoryResultRepository(challengeRepository: challengeRepo);
  return ProviderScope(
    key: ValueKey(currentUserId),
    overrides: [
      currentUserProvider.overrideWithValue(
        AppUser(
          id: currentUserId,
          displayName: 'Tugume Keith',
          role: role,
          photoUrl: profilePhotoUrl,
          registrationApproved: registrationApproved,
          registrationStatus: registrationApproved ? 'approved' : 'pending',
          joinRequestStatus:
              joinRequestStatus ??
              (registrationApproved ? 'approved' : 'notRequested'),
          paymentReference: paymentReference,
        ),
      ),
      authServiceProvider.overrideWith(
        (ref) => authService ?? DemoAuthService(),
      ),
      disputeRepositoryProvider.overrideWithValue(
        const EmptyDisputeRepository(),
      ),
      onlineStatusProvider.overrideWith((ref) => Stream.value(online)),
      deviceActionsProvider.overrideWithValue(
        deviceActions ?? _FakeDeviceActions(),
      ),
      rankingProvider.overrideWith(
        (ref) =>
            rankingStream ??
            Stream.value(
              _rankingEntries
                  .map(
                    (entry) => RankingEntry(
                      position: entry.position,
                      player: Player(
                        id: entry.player.id,
                        displayName: entry.player.displayName,
                        lastActivityAt: entry.player.lastActivityAt,
                        photoUrl: entry.player.id == 'player-2'
                            ? rankingPhotoUrl
                            : entry.player.photoUrl,
                      ),
                    ),
                  )
                  .toList(),
            ),
      ),
      challengeRepositoryProvider.overrideWith((ref) => challengeRepo),
      resultRepositoryProvider.overrideWith((ref) => resultsRepo),
      playerMatchHistoryProvider(currentUserId)
          .overrideWith((ref) async => matchHistory),
      rankingHistoryRepositoryProvider.overrideWithValue(
        _FixedRankingHistory(rankingHistory),
      ),
      notificationRepositoryProvider.overrideWith(
        (ref) => InMemoryNotificationRepository(),
      ),
      pendingRegistrationsProvider.overrideWith(
        (ref) => Stream.value(pendingRegistrations),
      ),
      adminNotificationsProvider.overrideWith(
        (ref) => Stream.value(adminNotifications),
      ),
      adminPlayerPointsProvider.overrideWith(
        (ref) => Stream.value(playerPoints),
      ),
      membershipApplicationRepositoryProvider.overrideWith(
        (ref) => membershipRepository ?? _MembershipApplicationRepositoryFake(),
      ),
      if (adminOverview != null)
        adminOverviewProvider.overrideWith((ref) async => adminOverview),
    ],
    child: const MukladderApp(),
  );
}

Future<void> _expectSignupError(
  WidgetTester tester,
  Object failure,
  String expectedMessage,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWith(
          (ref) => _FailingSignupAuthService(failure),
        ),
      ],
      child: const MaterialApp(home: AuthScreen()),
    ),
  );
  await tester.pumpAndSettle();

  final createAccountToggle = find.text('New player? Create an account');
  await _scrollToSignupControl(tester, createAccountToggle);
  await tester.tap(createAccountToggle);
  await tester.pumpAndSettle();
  final displayNameField = find.byType(TextField).at(0);
  await _scrollToSignupControl(tester, displayNameField);
  await tester.enterText(displayNameField, 'New Player');
  final emailField = find.byType(TextField).at(1);
  await _scrollToSignupControl(tester, emailField);
  await tester.enterText(emailField, 'new@example.com');
  final passwordField = find.byType(TextField).at(2);
  await _scrollToSignupControl(tester, passwordField);
  await tester.enterText(passwordField, 'password123');
  final submitButton = find.text('Create account');
  await _scrollToSignupControl(tester, submitButton);
  await tester.tap(submitButton);
  await tester.pumpAndSettle();

  expect(find.textContaining(expectedMessage), findsOneWidget);
}

Future<void> _scrollToSignupControl(WidgetTester tester, Finder control) async {
  for (var attempt = 0; attempt < 10 && control.evaluate().isEmpty; attempt++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
  }
  expect(control, findsOneWidget);
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
}

class _MembershipApplicationRepositoryFake
    implements MembershipApplicationRepository {
  int joinRequestCount = 0;
  final paymentReferences = <String>[];

  @override
  Future<void> requestToJoinLadder() async {
    joinRequestCount++;
  }

  @override
  Future<void> reportPayment({required String transactionReference}) async {
    paymentReferences.add(transactionReference);
  }
}

class _PlayerOnlyAuthService extends DemoAuthService {
  var signOutCalls = 0;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    return const AppUser(
      id: 'player-account',
      displayName: 'Player Account',
      role: AppRole.player,
    );
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _SuccessfulRegistrationAuthService extends DemoAuthService {
  var registerCalls = 0;

  @override
  Future<AppUser> register({
    required String email,
    required String password,
    required String displayName,
    Uint8List? profilePhoto,
  }) async {
    registerCalls++;
    return AppUser(
      id: 'new-player',
      displayName: displayName,
      role: AppRole.player,
      registrationApproved: false,
      registrationStatus: 'notRequested',
      joinRequestStatus: 'notRequested',
    );
  }
}

class _AdminAuthService extends DemoAuthService {
  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async => const AppUser(
    id: 'admin-account',
    displayName: 'Ladder Admin',
    role: AppRole.admin,
  );
}

class _FailingSignupAuthService extends DemoAuthService {
  _FailingSignupAuthService(this.failure);

  final Object failure;

  @override
  Future<AppUser> register({
    required String email,
    required String password,
    required String displayName,
    Uint8List? profilePhoto,
  }) async {
    throw failure;
  }
}

final _rankingEntries = [
  RankingEntry(
    position: 1,
    player: Player(
      id: 'player-2',
      displayName: 'Opponent',
      lastActivityAt: DateTime(2026, 11, 3),
    ),
  ),
  RankingEntry(
    position: 2,
    player: Player(
      id: 'demo-player-1',
      displayName: 'Tugume Keith',
      lastActivityAt: DateTime(2026, 11, 4),
    ),
  ),
];

final _incomingChallenge = Challenge(
  id: 'challenge-incoming',
  challengerId: 'player-3',
  challengedId: 'demo-player-1',
  type: ChallengeType.normal,
  status: ChallengeStatus.pending,
  createdAt: DateTime.now(),
);

final _acceptedChallenge = Challenge(
  id: 'challenge-accepted',
  challengerId: 'demo-player-1',
  challengedId: 'player-2',
  type: ChallengeType.normal,
  status: ChallengeStatus.accepted,
  createdAt: DateTime.now(),
);

class _FakeDeviceActions extends DeviceActions {
  _FakeDeviceActions();

  final sharedTexts = <String>[];
  final calendarEntries = <MatchCalendarEntry>[];
  final sharedFiles = <String>[];

  @override
  Future<bool> addToCalendar(MatchCalendarEntry entry) async {
    calendarEntries.add(entry);
    return true;
  }

  @override
  Future<void> shareText(String text, {String? subject}) async {
    sharedTexts.add(text);
  }

  @override
  Future<void> shareFile({
    required List<int> bytes,
    required String fileName,
    required String mimeType,
    String? subject,
  }) async {
    sharedFiles.add(fileName);
  }
}

class _DeletingAuthService extends DemoAuthService {
  bool deleted = false;

  @override
  Future<void> deleteAccount() async => deleted = true;
}

class _UnverifiedAuthService extends DemoAuthService {
  bool verified = false;
  int verificationEmailsSent = 0;

  @override
  Future<void> sendEmailVerification() async => verificationEmailsSent++;

  @override
  Future<bool> refreshEmailVerified() async => verified;
}

class _FixedRankingHistory implements RankingHistoryRepository {
  const _FixedRankingHistory(this.points);

  final List<RankingHistoryPoint> points;

  @override
  Future<List<RankingHistoryPoint>> getHistory(String playerId) async => points;
}

/// Scrolls [finder] into view and lets the scroll settle before tapping,
/// so taps work wherever the target sits on the screen.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}
