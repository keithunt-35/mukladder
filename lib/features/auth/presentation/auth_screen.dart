import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/app_brand.dart';
import '../../../app/theme/app_tokens.dart';
import '../../notifications/application/notification_providers.dart';
import '../../players/data/firebase_profile_photo_repository.dart';
import '../../players/presentation/player_avatar.dart';
import '../../players/presentation/profile_screen.dart';
import '../application/auth_providers.dart';
import '../domain/app_user.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({this.startRegistering = false, super.key});

  /// Opens on the create-account form (used by the join QR code).
  final bool startRegistering;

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
  String? _notice;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  bool _showPassword = false;
  Uint8List? _selectedProfilePhoto;
  final _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _registering = widget.startRegistering;
  }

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

  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() {
        _notice = null;
        _emailError = 'Enter your email address, then tap Forgot password.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
      _emailError = null;
    });
    try {
      await ref.read(authServiceProvider).sendPasswordReset(email: email);
      if (mounted) {
        setState(
          () => _notice =
              'If an account exists for $email, a password reset link is on '
              'its way. Check your inbox and spam folder.',
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final displayName = _displayNameController.text.trim();
    final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    setState(() {
      _error = null;
      _notice = null;
      _nameError = _registering && displayName.isEmpty
          ? 'Enter your display name.'
          : null;
      _emailError = emailPattern.hasMatch(email)
          ? null
          : 'Enter a valid email address.';
      _passwordError = password.length < 6
          ? 'Use at least 6 characters.'
          : null;
    });
    if (_nameError != null || _emailError != null || _passwordError != null) {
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
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              decoration: InputDecoration(
                labelText: 'Display name',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AutofillGroup(
            child: Column(
              children: [
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  onChanged: (_) {
                    if (_emailError != null) setState(() => _emailError = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'Email',
                    errorText: _emailError,
                    prefixIcon: const Icon(Icons.mail_outline),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _passwordController,
                  obscureText: !_showPassword,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: [
                    _registering
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  onChanged: (_) {
                    if (_passwordError != null) {
                      setState(() => _passwordError = null);
                    }
                  },
                  onSubmitted: (_) {
                    if (!_busy) _submit();
                  },
                  decoration: InputDecoration(
                    labelText: 'Password',
                    errorText: _passwordError,
                    helperText: _registering ? 'At least 6 characters' : null,
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _showPassword
                          ? 'Hide password'
                          : 'Show password',
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                      icon: Icon(
                        _showPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                ),
                if (!_registering)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : _resetPassword,
                      child: const Text('Forgot password?'),
                    ),
                  ),
              ],
            ),
          ),
          if (_notice != null) ...[
            const SizedBox(height: AppSpacing.md),
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: AppRadii.controlRadius,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.mark_email_read_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _notice!,
                        style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: AppRadii.controlRadius,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 20,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_registering ? 'Create account' : 'Sign in'),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _registering = !_registering;
                    _signInRole = AppRole.player;
                    _error = null;
                    _nameError = null;
                    _emailError = null;
                    _passwordError = null;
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
