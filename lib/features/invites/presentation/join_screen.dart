import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/application/auth_providers.dart';
import '../../auth/presentation/auth_screen.dart';

/// Target of the join QR code: sign-up for visitors, the ladder for members.
class JoinScreen extends ConsumerWidget {
  const JoinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/ladder');
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return const AuthScreen(startRegistering: true);
  }
}
