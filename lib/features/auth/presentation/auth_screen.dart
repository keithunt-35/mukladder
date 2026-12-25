import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/status_labels.dart';
import '../../../app/presentation/ui_kit.dart';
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

  void _toggleMode() {
    setState(() {
      _registering = !_registering;
      _signInRole = AppRole.player;
      _error = null;
      _notice = null;
      _nameError = null;
      _emailError = null;
      _passwordError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            BrandHero(
              shadow: false,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(AppRadii.hero + 8),
              ),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xl,
                topInset + AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.xxxl + AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AppBrandMark(size: 40),
                      const SizedBox(width: AppSpacing.md),
                      Text(
                        'MUKLadder',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  Text(
                    'Your ladder.\nYour game.',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    _registering
                        ? 'Create your player account, then request to join '
                              'the Makerere University tennis ladder.'
                        : 'Sign in to follow rankings and manage your '
                              'challenges.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.82),
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -AppSpacing.xxxl),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: AppRadii.heroRadius,
                    boxShadow: AppShadows.soft,
                  ),
                  child: Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.heroRadius,
                      side: BorderSide(color: colors.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: _buildForm(context),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                0,
                AppSpacing.page,
                AppSpacing.xl,
              ),
              child: Text(
                'Makerere University Tennis Ladder',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            _registering ? 'Create your account' : 'Welcome back',
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _registering
              ? 'It takes a minute. You can add a photo now or later.'
              : 'Choose how you are signing in.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (!_registering) ...[
          SegmentedButton<AppRole>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: AppRole.player, label: Text('Player')),
              ButtonSegment(value: AppRole.admin, label: Text('Admin')),
              ButtonSegment(value: AppRole.treasurer, label: Text('Treasurer')),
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
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.shield_outlined,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Admin and Treasurer access must be assigned by the project '
                  'owner. The selected role is checked after sign-in.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
        if (_registering) ...[
          Center(
            child: Semantics(
              button: true,
              label: _selectedProfilePhoto == null
                  ? 'Add profile photo (optional)'
                  : 'Change profile photo',
              excludeSemantics: true,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _busy ? null : _pickSignupPhoto,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    PlayerAvatar(
                      displayName: _displayNameController.text,
                      photoBytes: _selectedProfilePhoto,
                      radius: 40,
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.xs + 2),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.surfaceContainerLowest,
                            width: 3,
                          ),
                        ),
                        child: Icon(
                          Icons.photo_camera_rounded,
                          size: 16,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: _busy ? null : _pickSignupPhoto,
            child: Text(
              _selectedProfilePhoto == null
                  ? 'Add profile photo (optional)'
                  : 'Change profile photo',
            ),
          ),
          Text(
            'JPG image, up to 5 MB',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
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
              prefixIcon: const Icon(Icons.badge_outlined),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  prefixIcon: const Icon(Icons.mail_outline_rounded),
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
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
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
          Callout(
            message: _notice!,
            icon: Icons.mark_email_read_outlined,
            tone: StatusTone.success,
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.md),
          Callout(message: _error!, tone: StatusTone.danger),
        ],
        SizedBox(height: _registering ? AppSpacing.xl : AppSpacing.lg),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: colors.onSurfaceVariant,
                  ),
                )
              : Text(_registering ? 'Create account' : 'Sign in'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: _busy ? null : _toggleMode,
          child: Text(
            _registering
                ? 'Already have an account? Sign in'
                : 'New player? Create an account',
          ),
        ),
      ],
    );
  }
}
