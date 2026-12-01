import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/app_brand.dart';
import '../../notifications/application/notification_providers.dart';
import '../../players/data/firebase_profile_photo_repository.dart';
import '../../players/presentation/player_avatar.dart';
import '../../players/presentation/profile_screen.dart';
import '../application/auth_providers.dart';
import '../domain/app_user.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _displayNameController = TextEditingController();
  bool _registering = false;
  AppRole _signInRole = AppRole.player;
  bool _busy = false;
  String? _error;
  Uint8List? _selectedProfilePhoto;
  final _imagePicker = ImagePicker();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _pickSignupPhoto() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (image == null) {
        return;
      }
      final bytes = await image.readAsBytes();
      if (bytes.length > FirebaseProfilePhotoRepository.maximumPhotoSizeBytes) {
        if (mounted) {
          setState(() => _error = 'Choose a photo no larger than 5 MB.');
        }
        return;
      }
      if (mounted) {
        setState(() => _selectedProfilePhoto = bytes);
      }
    } on PlatformException {
      if (mounted) {
        setState(() => _error = 'Could not open the photo gallery.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final displayName = _displayNameController.text.trim();
    if (!email.contains('@') || password.length < 6) {
      setState(
        () => _error =
            'Enter a valid email and a password of at least 6 characters.',
      );
      return;
    }
    if (_registering && displayName.isEmpty) {
      setState(() => _error = 'Enter your display name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final service = ref.read(authServiceProvider);
      if (_registering) {
        await service.register(
          email: email,
          password: password,
          displayName: displayName,
          profilePhoto: _selectedProfilePhoto,
        );
        ref.invalidate(authStateProvider);
        if (mounted) {
          context.go('/ladder');
        }
      } else {
        final user = await service.signIn(email: email, password: password);
        if (user.role != _signInRole) {
          await signOutAndForgetDevice(ref, user.id);
          throw StateError(
            'This account is registered as ${user.role.label}. '
            'Choose ${user.role.label} sign-in and try again.',
          );
        }
        if (mounted) {
          context.go(switch (user.role) {
            AppRole.admin => '/admin',
            AppRole.treasurer => '/treasurer',
            AppRole.player => '/ladder',
          });
        }
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() => _error = _authErrorMessage(error));
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(() => _error = profilePhotoError(error));
      }
    } on ArgumentError catch (error) {
      if (mounted) {
        setState(() => _error = error.message?.toString());
      }
    } on StateError catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  String _authErrorMessage(FirebaseAuthException error) {
    final backendConfigurationMissing =
        error.message?.toUpperCase().contains('CONFIGURATION_NOT_FOUND') ??
        false;
    if (error.code == 'configuration-not-found' ||
        backendConfigurationMissing) {
      return 'Firebase Authentication is not fully configured for project '
          'mukladder-4351c. In Firebase Console open Authentication, finish '
          'setting it up, then enable Email/Password under Sign-in method. '
          'Confirm the Android app is registered in this same project.';
    }

    return switch (error.code) {
      'email-already-in-use' =>
        'That email already has an Authentication account. Sign in instead. '
            'If its player profile was not saved earlier, signing in will retry '
            'the profile setup.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'The email or password is incorrect.',
      'weak-password' => 'Choose a stronger password (at least 6 characters).',
      'invalid-email' => 'Enter a valid email address.',
      'operation-not-allowed' =>
        'Email/Password sign-up is not enabled for Firebase project '
            'mukladder-4351c. In Firebase Console open Authentication > '
            'Sign-in method and enable Email/Password.',
      'network-request-failed' =>
        'Firebase could not reach the network. Check the tablet’s internet '
            'connection and try again.',
      'too-many-requests' =>
        'Firebase temporarily blocked requests from this device. Wait a few '
            'minutes and try again.',
      'app-not-authorized' || 'invalid-api-key' =>
        'This Android app is not authorized by the Firebase project. Verify '
            'the registered Android package and API key configuration.',
      _ =>
        'Firebase Authentication failed (${error.code}). '
            '${error.message ?? 'Check Authentication > Sign-in method and '
                    'the Firebase project configuration, then try again.'}',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppBrandLockup(compact: true)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 24),
          const Center(child: AppBrandMark(size: 84)),
          const SizedBox(height: 20),
          Text(
            'Your ladder. Your game.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'Sign in to follow rankings and manage your challenges.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 28),
          if (!_registering) ...[
            SegmentedButton<AppRole>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: AppRole.player, label: Text('Player')),
                ButtonSegment(value: AppRole.admin, label: Text('Admin')),
                ButtonSegment(
                  value: AppRole.treasurer,
                  label: Text('Treasurer'),
                ),
              ],
              selected: {_signInRole},
              onSelectionChanged: _busy
                  ? null
                  : (selection) {
                      setState(() {
                        _signInRole = selection.single;
                        _error = null;
                      });
                    },
            ),
            const SizedBox(height: 8),
            Text(
              'Admin and Treasurer access must be assigned by the project '
              'owner. The selected role is checked after sign-in.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
          ],
          if (_registering) ...[
            Center(
              child: Column(
                children: [
                  PlayerAvatar(
                    displayName: _displayNameController.text,
                    photoBytes: _selectedProfilePhoto,
                    radius: 36,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickSignupPhoto,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(
                      _selectedProfilePhoto == null
                          ? 'Add profile photo (optional)'
                          : 'Change profile photo',
                    ),
                  ),
                  const Text('JPG image, up to 5 MB'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _displayNameController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Display name'),
            ),
          ],
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          TextField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(
              _busy
                  ? 'Please wait...'
                  : _registering
                  ? 'Create account'
                  : 'Sign in',
            ),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _registering = !_registering;
                    _signInRole = AppRole.player;
                    _error = null;
                  }),
            child: Text(
              _registering
                  ? 'Already have an account? Sign in'
                  : 'New player? Create an account',
            ),
          ),
        ],
      ),
    );
  }
}
