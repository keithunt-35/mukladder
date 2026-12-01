import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/access_screens.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../disputes/presentation/dispute_queue_card.dart';
import '../../exports/presentation/export_menu.dart';
import '../../invites/presentation/invite_card.dart';
import '../../players/presentation/player_avatar.dart';
import '../application/admin_notification_providers.dart';
import '../application/admin_overview_provider.dart';
import '../application/admin_registration_providers.dart';
import '../domain/admin_player_points.dart';
import '../domain/pending_registration.dart';
import 'admin_summary_card.dart';
import 'announcement_card.dart';

class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const AuthenticationRequiredScreen();
    }
    if (user.role != AppRole.admin) {
      return const RoleDeniedScreen(requiredRole: AppRole.admin);
    }

    final overview = ref.watch(adminOverviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: const AppBrandLockup(compact: true),
        actions: [
          const ExportMenuButton(),
          IconButton(
            tooltip: 'Refresh admin overview',
            onPressed: () => ref.invalidate(adminOverviewProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: overview.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 40),
                const SizedBox(height: 12),
                const Text('Unable to load the admin overview.'),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => ref.invalidate(adminOverviewProvider),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (data) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Tournament operations',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'A live overview of players, challenges, results, and activity.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            const _AdminMembershipAlerts(),
            const SizedBox(height: 12),
            const AnnouncementCard(),
            const InviteCard(),
            const SizedBox(height: 12),
            const _PendingRegistrationQueue(),
            const SizedBox(height: 12),
            const DisputeQueueCard(),
            const SizedBox(height: 12),
            AdminStatGrid(
              stats: [
                AdminStat(
                  title: 'Active players',
                  value: '${data.activePlayers}',
                  caption: 'of ${data.totalPlayers} registered',
                  icon: Icons.groups_2_outlined,
                ),
                AdminStat(
                  title: 'Payments to verify',
                  value: '${data.paymentsToVerify}',
                  caption: 'Reported by players',
                  icon: Icons.payments_outlined,
                  needsAttention: data.paymentsToVerify > 0,
                ),
                AdminStat(
                  title: 'Results to review',
                  value: '${data.unresolvedResults}',
                  caption: 'Submitted or disputed',
                  icon: Icons.fact_check_outlined,
                  needsAttention: data.unresolvedResults > 0,
                ),
                AdminStat(
                  title: 'Pending challenges',
                  value: '${data.pendingChallenges}',
                  caption: 'Awaiting a reply',
                  icon: Icons.sports_tennis_outlined,
                ),
                AdminStat(
                  title: 'Matches this week',
                  value: '${data.matchesThisWeek}',
                  caption: 'Completed in 7 days',
                  icon: Icons.emoji_events_outlined,
                ),
                AdminStat(
                  title: 'Audit events',
                  value: '${data.auditEvents}',
                  caption: 'Recorded activity',
                  icon: Icons.history,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _AdminPlayerPointsSection(),
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: const ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Ladder positions remain protected'),
                subtitle: Text(
                  'Manual points are tracked separately and do not change '
                  'ladder positions. Match-result ranking decisions still '
                  'require confirmed rules and trusted backend workflows.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminMembershipAlerts extends ConsumerWidget {
  const _AdminMembershipAlerts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(adminNotificationsProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Membership alerts',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            notifications.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => const Text(
                'Unable to load Admin alerts. Refresh to try again.',
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.notifications_none),
                    title: Text('No new membership alerts'),
                  );
                }
                return Column(
                  children: items
                      .map(
                        (item) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.notifications_active),
                          title: Text(item.title),
                          subtitle: Text(item.body),
                          isThreeLine: true,
                        ),
                      )
                      .toList(growable: false),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingRegistrationQueue extends ConsumerWidget {
  const _PendingRegistrationQueue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingRegistrationsProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pending registrations',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Verify the UGX 40,000 payment, then assign an initial position.',
            ),
            const SizedBox(height: 8),
            pending.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (error, _) => Column(
                children: [
                  const Text('Unable to load pending registrations.'),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(pendingRegistrationsProvider),
                    child: const Text('Try again'),
                  ),
                ],
              ),
              data: (registrations) {
                if (registrations.isEmpty) {
                  return const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.check_circle_outline),
                    title: Text('No pending registrations'),
                  );
                }
                return Column(
                  children: registrations
                      .map(
                        (registration) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: PlayerAvatar(
                            displayName: registration.displayName,
                            photoUrl: registration.photoUrl,
                            radius: 22,
                          ),
                          title: Text(registration.displayName),
                          subtitle: Text(
                            [
                              if (registration.email.isNotEmpty)
                                registration.email,
                              if (registration.paymentReported)
                                'Payment reference: '
                                    '${registration.paymentReference ?? 'not available'} '
                                    '(verify in MTN MoMo)',
                              if (!registration.paymentReported)
                                'Request received; awaiting payment report',
                            ].join('\n'),
                          ),
                          isThreeLine: true,
                          trailing: registration.paymentReported
                              ? FilledButton(
                                  onPressed: () => _approveRegistration(
                                    context,
                                    ref,
                                    registration,
                                  ),
                                  child: const Text('Review'),
                                )
                              : const Chip(label: Text('Awaiting payment')),
                        ),
                      )
                      .toList(growable: false),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approveRegistration(
    BuildContext context,
    WidgetRef ref,
    PendingRegistration registration,
  ) async {
    try {
      final repository = ref.read(adminRegistrationRepositoryProvider);
      final suggestedPosition = await repository.suggestedPosition();
      if (!context.mounted) {
        return;
      }
      final controller = TextEditingController(
        text: suggestedPosition.toString(),
      );
      final initialPosition = await showDialog<int>(
        context: context,
        builder: (dialogContext) {
          var paymentVerified = false;
          return StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('Verify payment and assign position'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Confirm that ${registration.displayName} paid '
                    'UGX ${PendingRegistration.membershipFeeDisplay}. '
                    'Verify reference ${registration.paymentReference ?? 'not available'} '
                    'in MTN MoMo before approving. '
                    'The ladder currently has positions 1 to '
                    '${suggestedPosition - 1}.',
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: paymentVerified,
                    onChanged: (value) {
                      setDialogState(() => paymentVerified = value ?? false);
                    },
                    title: const Text('I verified this payment externally'),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Initial position',
                      helperText: 'Choose 1 to $suggestedPosition',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: paymentVerified
                      ? () {
                          final value = int.tryParse(controller.text);
                          if (value != null &&
                              value > 0 &&
                              value <= suggestedPosition) {
                            Navigator.pop(dialogContext, value);
                          }
                        }
                      : null,
                  child: const Text('Verify payment & approve'),
                ),
              ],
            ),
          );
        },
      );
      controller.dispose();
      if (initialPosition == null || !context.mounted) {
        return;
      }
      await repository.approveRegistration(
        userId: registration.userId,
        initialPosition: initialPosition,
        paymentVerified: true,
      );
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${registration.displayName} approved at position '
              '$initialPosition.',
            ),
          ),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message ?? error.code)));
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message ?? error.code)));
      }
    } on StateError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on ArgumentError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message?.toString() ?? 'Invalid input')),
        );
      }
    }
  }
}

class _AdminPlayerPointsSection extends ConsumerWidget {
  const _AdminPlayerPointsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points = ref.watch(adminPlayerPointsProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Player points',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'View every player’s total or add an audited points adjustment.',
            ),
            const SizedBox(height: 8),
            points.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (error, _) => Column(
                children: [
                  const Text('Unable to load player points.'),
                  TextButton(
                    onPressed: () => ref.invalidate(adminPlayerPointsProvider),
                    child: const Text('Try again'),
                  ),
                ],
              ),
              data: (players) => players.isEmpty
                  ? const ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('No players found'),
                    )
                  : Column(
                      children: players
                          .map((player) {
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(player.displayName),
                              subtitle: player.canReceivePoints
                                  ? null
                                  : const Text('Pending approval or inactive'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${player.totalPoints} pts',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: player.canReceivePoints
                                        ? () => _addPoints(context, ref, player)
                                        : null,
                                    child: const Text('Add points'),
                                  ),
                                ],
                              ),
                            );
                          })
                          .toList(growable: false),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addPoints(
    BuildContext context,
    WidgetRef ref,
    AdminPlayerPoints player,
  ) async {
    final pointsController = TextEditingController();
    final reasonController = TextEditingController();
    final adjustment = await showDialog<(int, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Add points to ${player.displayName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: pointsController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Points to add',
                helperText: 'Use a positive whole number.',
              ),
            ),
            TextField(
              controller: reasonController,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Reason',
                helperText: 'Required for the audit history.',
              ),
            ),
            const Text(
              'This changes the points total only, not the ladder position.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final amount = int.tryParse(pointsController.text);
              final reason = reasonController.text.trim();
              if (amount != null && amount > 0 && reason.isNotEmpty) {
                Navigator.pop(dialogContext, (amount, reason));
              }
            },
            child: const Text('Add points'),
          ),
        ],
      ),
    );
    pointsController.dispose();
    reasonController.dispose();
    if (adjustment == null || !context.mounted) {
      return;
    }

    try {
      await ref
          .read(adminPointsRepositoryProvider)
          .addPoints(
            playerId: player.playerId,
            points: adjustment.$1,
            reason: adjustment.$2,
          );
      ref.invalidate(adminPlayerPointsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Points added to ${player.displayName}.')),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message ?? error.code)));
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message ?? error.code)));
      }
    } on StateError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }
}
