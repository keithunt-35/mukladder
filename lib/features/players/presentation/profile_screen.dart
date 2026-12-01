import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/access_screens.dart';
import '../../../app/localization/app_locale.dart';
import '../../../app/presentation/date_labels.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../notifications/application/notification_providers.dart';
import '../../results/application/result_providers.dart';
import '../../results/domain/player_match_history_entry.dart';
import '../data/firebase_profile_photo_repository.dart';
import '../../onboarding/presentation/onboarding_screen.dart';
import 'player_avatar.dart';
import 'player_insights.dart';

String profilePhotoError(FirebaseException error) {
  if (error.plugin == 'cloud_firestore') {
    if (error.code == 'permission-denied') {
      return 'Firebase Authentication may have created your account, but '
          'Firestore blocked saving the player profile. Publish the current '
          'firestore.rules to project mukladder-4351c, then sign in again to '
          'finish setup.';
    }
    return 'Firestore could not save the account profile '
        '(${error.code}: ${error.message ?? 'no additional details'}).';
  }
  if (error.plugin == 'firebase_storage') {
    return switch (error.code) {
      'object-not-found' =>
        'Firebase Storage cannot find this photo in the configured bucket. '
            'Ask the project owner to confirm or create the bucket configured '
            'for this app, then check Storage > Files for the uploaded photo.',
      'bucket-not-found' =>
        'The Firebase Storage bucket is not available. Ask the project '
            'owner to enable the configured bucket.',
      'unauthorized' || 'unauthenticated' =>
        'Firebase Storage rejected this upload. Check that you are signed '
            'in and that the deployed Storage rules allow your own photo.',
      _ => error.message ?? 'Could not upload the profile photo.',
    };
  }
  return error.message ?? 'Could not save your account or profile photo.';
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const AuthenticationRequiredScreen();
    }

    return Scaffold(
      appBar: AppBar(title: const AppBrandLockup(compact: true)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 12),
          Center(child: _ProfilePhotoEditor(user: user)),
          const SizedBox(height: 16),
          Text(
            user.displayName,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(user.role.label, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          if (user.role == AppRole.player && user.registrationApproved) ...[
            PlayerStatsSection(userId: user.id),
            const SizedBox(height: 24),
            RankingHistoryCard(userId: user.id),
            const SizedBox(height: 24),
          ],
          _PlayerMatchHistorySection(userId: user.id),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              leading: Icon(Icons.verified_user_outlined),
              title: Text('Account'),
              subtitle: Text('Signed in with your MUKLadder account.'),
            ),
          ),
          if (user.role == AppRole.admin) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => context.go('/admin'),
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('Open admin workspace'),
            ),
          ],
          if (user.role == AppRole.treasurer) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => context.go('/treasurer'),
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('Open treasurer workspace'),
            ),
          ],
          const SizedBox(height: 12),
          const _LanguageTile(),
          Card(
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('How the ladder works'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showHowTheLadderWorks(context),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: () => signOutAndForgetDevice(ref, user.id),
            child: Text(AppLocalizations.of(context).signOut),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _confirmDeleteAccount(context, ref),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
  }
}

Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => const DeleteAccountDialog(),
  );
  if (confirmed != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(authServiceProvider).deleteAccount();
    ref.invalidate(authStateProvider);
    messenger.showSnackBar(
      const SnackBar(content: Text('Your account has been deleted.')),
    );
  } on StateError catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
  }
}

/// Explains what deletion removes and asks the user to type DELETE.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _confirmation.text.trim().toUpperCase() == 'DELETE';
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This permanently removes your sign-in, name, email, photo, '
              'devices and notifications. It cannot be undone.\n\n'
              'Past match results stay in the ladder history without your '
              'name. If you hold a ladder position it is shown as '
              '"Former player" until the Ladder Admin decides what happens '
              'to it. Finish any open challenges first.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _confirmation,
              autocorrect: false,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Type DELETE to confirm',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: ready ? () => Navigator.of(context).pop(true) : null,
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}

class _LanguageTile extends ConsumerWidget {
  const _LanguageTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final selected = ref.watch(appLocaleProvider);
    final current = selected == null
        ? strings.languageSystem
        : appLanguages
              .firstWhere((l) => l.$1.languageCode == selected.languageCode)
              .$2;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.translate),
        title: Text(strings.language),
        subtitle: Text(current),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _choose(context, ref, selected),
      ),
    );
  }

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    Locale? selected,
  ) async {
    final strings = AppLocalizations.of(context);
    // Returns '' for "phone language" and null when dismissed.
    final code = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: RadioGroup<String>(
          groupValue: selected?.languageCode ?? '',
          onChanged: (code) => Navigator.of(sheetContext).pop(code),
          child: ListView(
            shrinkWrap: true,
            children: [
              RadioListTile<String>(
                value: '',
                title: Text(strings.languageSystem),
              ),
              for (final (locale, name) in appLanguages)
                RadioListTile<String>(
                  value: locale.languageCode,
                  title: Text(name),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Text(
                  strings.languageDraftNote,
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // Change the language only after the sheet has closed, because the
    // whole app rebuilds with the new language.
    if (code == null) return;
    await ref
        .read(appLocaleProvider.notifier)
        .select(code.isEmpty ? null : Locale(code));
  }
}

class _PlayerMatchHistorySection extends ConsumerWidget {
  const _PlayerMatchHistorySection({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(playerMatchHistoryProvider(userId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Match history', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        history.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (error, _) => Card(
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: const Text('Unable to load match history'),
              subtitle: Text(error.toString()),
              trailing: IconButton(
                tooltip: 'Retry match history',
                onPressed: () =>
                    ref.invalidate(playerMatchHistoryProvider(userId)),
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
          data: (entries) => entries.isEmpty
              ? const Card(
                  child: ListTile(
                    leading: Icon(Icons.sports_tennis_outlined),
                    title: Text('No match history yet'),
                    subtitle: Text(
                      'Confirmed and submitted match scores will appear here.',
                    ),
                  ),
                )
              : Column(
                  children: entries
                      .map((entry) => _MatchHistoryCard(entry: entry))
                      .toList(growable: false),
                ),
        ),
      ],
    );
  }
}

class _MatchHistoryCard extends StatelessWidget {
  const _MatchHistoryCard({required this.entry});

  final PlayerMatchHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final dateLabel = friendlyDay(entry.playedAt);
    final outcome = switch (entry.viewerWon) {
      true => 'Won · ',
      false => 'Lost · ',
      null => '',
    };
    return Card(
      child: ListTile(
        leading: const Icon(Icons.sports_tennis_outlined),
        title: Text('vs ${entry.opponentName}'),
        subtitle: Text(
          '${outcome}Score: ${entry.score} · ${entry.statusLabel} · '
          '$dateLabel',
        ),
        isThreeLine: true,
        trailing: Text(
          entry.challengeTypeLabel,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ),
    );
  }
}

class _ProfilePhotoEditor extends ConsumerStatefulWidget {
  const _ProfilePhotoEditor({required this.user});

  final AppUser user;

  @override
  ConsumerState<_ProfilePhotoEditor> createState() =>
      _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends ConsumerState<_ProfilePhotoEditor> {
  final _picker = ImagePicker();
  String? _photoUrl;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _photoUrl = widget.user.photoUrl;
  }

  Future<void> _choosePhoto() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final image = await _picker.pickImage(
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
        setState(() => _error = 'Choose a photo no larger than 5 MB.');
        return;
      }

      final updatedUser = await ref
          .read(authServiceProvider)
          .updateProfilePhoto(profilePhoto: bytes);
      if (!mounted) {
        return;
      }
      setState(() => _photoUrl = updatedUser.photoUrl);
      ref.invalidate(authStateProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile photo updated.')));
    } on PlatformException {
      if (mounted) {
        setState(() => _error = 'Could not open the photo gallery.');
      }
    } on StateError catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } on ArgumentError catch (error) {
      if (mounted) {
        setState(() => _error = error.message?.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        PlayerAvatar(
          displayName: widget.user.displayName,
          photoUrl: _photoUrl,
          radius: 42,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy ? null : _choosePhoto,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.photo_camera_outlined),
          label: Text(_busy ? 'Uploading...' : 'Change profile photo'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }
}
