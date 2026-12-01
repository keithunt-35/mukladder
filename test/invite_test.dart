import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/app/platform/device_actions.dart';
import 'package:mukladder/features/auth/application/auth_providers.dart';
import 'package:mukladder/features/auth/data/demo_auth_service.dart';
import 'package:mukladder/features/invites/domain/join_link.dart';
import 'package:mukladder/features/invites/presentation/invite_card.dart';
import 'package:mukladder/features/invites/presentation/join_screen.dart';
import 'package:qr_flutter/qr_flutter.dart';

class _RecordingActions extends DeviceActions {
  final texts = <String>[];

  @override
  Future<void> shareText(String text, {String? subject}) async =>
      texts.add(text);
}

void main() {
  test('join link maps to the join route', () {
    final uri = Uri.parse(joinLink);
    expect(uri.scheme, 'mukladder');
    expect(uri.host, 'app');
    expect(uri.path, joinPath);
    expect(joinInviteText, contains(joinLink));
  });

  testWidgets('Admin shows the join QR code and shares the link', (
    tester,
  ) async {
    final actions = _RecordingActions();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [deviceActionsProvider.overrideWithValue(actions)],
        child: const MaterialApp(home: Scaffold(body: InviteCard())),
      ),
    );
    await tester.tap(find.text('Show'));
    await tester.pumpAndSettle();

    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr, isNotNull);
    expect(find.text('Scan to join'), findsOneWidget);
    await tester.tap(find.text('Share link'));
    await tester.pump();
    expect(actions.texts.single, contains(joinLink));
  });

  testWidgets('join screen opens the create-account form when signed out', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(null),
          authServiceProvider.overrideWith((ref) => DemoAuthService()),
        ],
        child: const MaterialApp(home: JoinScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Already have an account? Sign in'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Create account'), findsOneWidget);
  });
}
