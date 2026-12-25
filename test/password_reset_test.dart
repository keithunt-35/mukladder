import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/features/auth/application/auth_providers.dart';
import 'package:mukladder/features/auth/data/demo_auth_service.dart';
import 'package:mukladder/features/auth/presentation/auth_screen.dart';

class _RecordingAuth extends DemoAuthService {
  final resets = <String>[];

  @override
  Future<void> sendPasswordReset({required String email}) async =>
      resets.add(email);
}

Future<_RecordingAuth> _pump(WidgetTester tester) async {
  final auth = _RecordingAuth();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserProvider.overrideWithValue(null),
        authServiceProvider.overrideWith((ref) => auth),
      ],
      child: const MaterialApp(home: AuthScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return auth;
}

void main() {
  testWidgets('asks for an email before sending a reset link', (tester) async {
    final auth = await _pump(tester);
    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(auth.resets, isEmpty);
    expect(
      find.text('Enter your email address, then tap Forgot password.'),
      findsOneWidget,
    );
  });

  testWidgets('sends a reset link without revealing membership', (
    tester,
  ) async {
    final auth = await _pump(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      ' amina@example.test ',
    );
    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(auth.resets, ['amina@example.test']);
    expect(
      find.textContaining('If an account exists for amina@example.test'),
      findsOneWidget,
    );
  });

  testWidgets('the reset link is only offered on the sign-in form', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(null),
          authServiceProvider.overrideWith((ref) => DemoAuthService()),
        ],
        child: const MaterialApp(home: AuthScreen(startRegistering: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Forgot password?'), findsNothing);
  });
}
