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
import '../../../app/presentation/status_labels.dart';
import '../../../app/presentation/ui_kit.dart';
import '../../../app/theme/app_tokens.dart';
import '../../ladder/application/ranking_providers.dart';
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

    final strings = AppLocalizations.of(context);
    final isRankedPlayer =
        user.role == AppRole.player && user.registrationApproved;
    final position = isRankedPlayer
        ? ref
              .watch(rankingProvider)
              .maybeWhen(
                data: (entries) {
                  for (final entry in entries) {
                    if (entry.player.id == user.id) return entry.position;
                  }
                  return null;
                },
                orElse: () => null,
              )
        : null;

    return Scaffold(
      appBar: AppBar(title: const AppBrandLockup(compact: true)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.xs,
          AppSpacing.page,
          AppSpacing.xxl,
        ),
        children: [
          BrandHero(
            child: Column(
              children: [
                _ProfilePhotoEditor(user: user),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  user.displayName,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    HeroChip(
                      icon: switch (user.role) {
                        AppRole.admin => Icons.admin_panel_settings_outlined,
                        AppRole.treasurer =>
                          Icons.account_balance_wallet_outlined,
                        AppRole.player => Icons.sports_tennis_rounded,
                      },
                      label: user.role.label,
                    ),
                    if (position != null)
                      HeroChip(
                        icon: Icons.leaderboard_rounded,
                        label: '#$position on the ladder',
                      ),
                    if (user.role == AppRole.player &&
                        !user.registrationApproved)
                      const HeroChip(
                        icon: Icons.hourglass_top_rounded,
                        label: 'Awaiting approval',
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.section),
          if (isRankedPlayer) ...[
            PlayerStatsSection(userId: user.id),
            const SizedBox(height: AppSpacing.section),
            RankingHistoryCard(userId: user.id),
            const SizedBox(height: AppSpacing.section),
          ],
          if (user.role == AppRole.player) ...[
            _PlayerMatchHistorySection(userId: user.id),
            const SizedBox(height: AppSpacing.section),
          ],
          const SectionHeader(title: 'Settings'),
          GroupedCard(
            children: [
              const GroupedTile(
                icon: Icons.verified_user_outlined,
                tone: StatusTone.success,
                title: 'Account',
                subtitle: 'Signed in with your MUKLadder account.',
              ),
              if (user.role == AppRole.admin)
                GroupedTile(
                  icon: Icons.admin_panel_settings_outlined,
                  tone: StatusTone.info,
                  title: 'Open admin workspace',
                  subtitle: 'Registrations, disputes and announcements',
                  onTap: () => context.go('/admin'),
                ),
              if (user.role == AppRole.treasurer)
                GroupedTile(
                  icon: Icons.account_balance_wallet_outlined,
                  tone: StatusTone.info,
                  title: 'Open treasurer workspace',
                  subtitle: 'Payment status for every member',
                  onTap: () => context.go('/treasurer'),
                ),
              const _LanguageTile(),
              GroupedTile(
                icon: Icons.menu_book_outlined,
                title: 'How the ladder works',
                subtitle: 'Challenges, results and positions in brief',
                onTap: () => showHowTheLadderWorks(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          GroupedCard(
            children: [
              GroupedTile(
                icon: Icons.logout_rounded,
                title: strings.signOut,
                onTap: () => signOutAndForgetDevice(ref, user.id),
              ),
              GroupedTile(
                icon: Icons.delete_outline_rounded,
                title: 'Delete account',
                destructive: true,
                onTap: () => _confirmDeleteAccount(context, ref),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'MUKLadder · Makerere University Tennis Ladder',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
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
    return GroupedTile(
      icon: Icons.translate_rounded,
      title: strings.language,
      subtitle: current,
      onTap: () => _choose(context, ref, selected),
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Match history'),
        history.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (error, _) => Card(
            child: ListTile(
              leading: const IconTile(
                icon: Icons.error_outline_rounded,
                tone: StatusTone.danger,
                size: 36,
              ),
              title: const Text('Unable to load match history'),
              subtitle: Text(error.toString()),
              trailing: IconButton(
                tooltip: 'Retry match history',
                onPressed: () =>
                    ref.invalidate(playerMatchHistoryProvider(userId)),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          ),
          data: (entries) => entries.isEmpty
              ? const Card(
                  child: ListTile(
                    leading: IconTile(
                      icon: Icons.sports_tennis_outlined,
                      tone: StatusTone.neutral,
                      size: 36,
                    ),
                    title: Text('No match history yet'),
                    subtitle: Text(
                      'Confirmed and submitted match scores will appear here.',
                    ),
                  ),
                )
              : Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < entries.length; i++) ...[
                        if (i > 0) const Divider(indent: 68),
                        _MatchHistoryRow(entry: entries[i]),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _MatchHistoryRow extends StatelessWidget {
  const _MatchHistoryRow({required this.entry});

  final PlayerMatchHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dateLabel = friendlyDay(entry.playedAt);
    final (letter, tone, outcome) = switch (entry.viewerWon) {
      true => ('W', StatusTone.success, 'Won · '),
      false => ('L', StatusTone.danger, 'Lost · '),
      null => ('–', StatusTone.neutral, ''),
    };
    final (background, foreground) = toneColors(context, tone);
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Text(
          letter,
          semanticsLabel: outcome.isEmpty ? null : outcome,
          style: theme.textTheme.titleSmall?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      title: Text('vs ${entry.opponentName}'),
      subtitle: Text(
        '${outcome}Score: ${entry.score} · ${entry.statusLabel} · '
        '$dateLabel',
      ),
      isThreeLine: true,
      trailing: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          borderRadius: AppRadii.pillRadius,
        ),
        child: Text(
          entry.challengeTypeLabel,
          style: theme.textTheme.labelSmall,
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
        Semantics(
          button: true,
          label: _busy ? 'Uploading profile photo' : 'Change profile photo',
          excludeSemantics: true,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _busy ? null : _choosePhoto,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.accent, width: 2),
                  ),
                  child: PlayerAvatar(
                    displayName: widget.user.displayName,
                    photoUrl: _photoUrl,
                    radius: 44,
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.brand, width: 3),
                    ),
                    child: _busy
                        ? const Padding(
                            padding: EdgeInsets.all(7),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onAccent,
                            ),
                          )
                        : const Icon(
                            Icons.photo_camera_rounded,
                            size: 16,
                            color: AppColors.onAccent,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.md),
          Callout(message: _error!, tone: StatusTone.danger),
        ],
      ],
    );
  }
}
