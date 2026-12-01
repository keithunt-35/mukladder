import 'package:flutter/material.dart';

import '../../features/auth/domain/app_user.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../app_brand.dart';

class AuthenticationRequiredScreen extends StatelessWidget {
  const AuthenticationRequiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthScreen();
  }
}

class RoleDeniedScreen extends StatelessWidget {
  const RoleDeniedScreen({required this.requiredRole, super.key});

  final AppRole requiredRole;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppBrandLockup(compact: true)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'This area is restricted to ${requiredRole.label} users. '
            'Your account does not have permission to view this workspace.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
