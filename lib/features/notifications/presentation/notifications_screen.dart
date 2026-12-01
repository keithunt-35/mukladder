import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/empty_state.dart';
import '../../../app/theme/app_tokens.dart';
import '../application/notification_providers.dart';
import '../domain/notification.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(title: const AppBrandLockup(compact: true)),
      body: notifications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Unable to load alerts',
            message: 'Check your connection and try again.',
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(notificationsProvider),
          ),
        ),
        data: (snapshot) => snapshot.notifications.isEmpty
            ? _NotificationStateView(snapshot: snapshot)
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [
                  _NotificationSyncBanner(snapshot: snapshot),
                  for (final notification in snapshot.notifications)
                    _NotificationTile(notification: notification),
                ],
              ),
      ),
    );
  }
}

class _NotificationStateView extends StatelessWidget {
  const _NotificationStateView({required this.snapshot});

  final NotificationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        _NotificationSyncBanner(snapshot: snapshot),
        const EmptyState(
          icon: Icons.notifications_none,
          title: 'No alerts yet',
          message:
              'Challenges, results and membership updates will show up here.',
        ),
      ],
    );
  }
}

class _NotificationSyncBanner extends StatelessWidget {
  const _NotificationSyncBanner({required this.snapshot});

  final NotificationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final message = switch (snapshot.state) {
      NotificationSyncState.synchronized => 'Saved on this device',
      NotificationSyncState.stale => 'These alerts may be out of date',
      NotificationSyncState.offline => 'Offline: showing saved alerts',
      NotificationSyncState.rejected =>
        snapshot.rejectedWrite ?? 'Alert storage was rejected',
    };
    return Card(
      color: snapshot.state == NotificationSyncState.synchronized
          ? null
          : Theme.of(context).colorScheme.errorContainer,
      child: ListTile(
        leading: const Icon(Icons.sync_problem_outlined),
        title: Text(message),
        subtitle: snapshot.lastSyncedAt == null
            ? null
            : Text('Last saved: ${snapshot.lastSyncedAt}'),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(
          notification.isRead
              ? Icons.notifications_none
              : Icons.notifications_active,
        ),
        title: Text(notification.title),
        subtitle: Text(notification.body),
      ),
    );
  }
}
