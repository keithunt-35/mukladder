import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_brand.dart';
import '../../../app/presentation/date_labels.dart';
import '../../../app/presentation/empty_state.dart';
import '../../../app/presentation/status_labels.dart';
import '../../../app/presentation/ui_kit.dart';
import '../../../app/theme/app_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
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
        data: (snapshot) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(notificationsProvider),
          child: _NotificationList(snapshot: snapshot),
        ),
      ),
    );
  }
}

class _NotificationList extends StatelessWidget {
  const _NotificationList({required this.snapshot});

  final NotificationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final items = [...snapshot.notifications]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final unread = items.where((item) => !item.isRead).length;
    final now = DateTime.now();
    final today = <AppNotification>[];
    final earlier = <AppNotification>[];
    for (final item in items) {
      (friendlyDay(item.createdAt, now: now) == 'Today' ? today : earlier).add(
        item,
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.xs,
        AppSpacing.page,
        AppSpacing.xxl,
      ),
      children: [
        ScreenTitle(
          title: AppLocalizations.of(context).navAlerts,
          subtitle: items.isEmpty
              ? 'Updates about your matches and membership.'
              : unread == 0
              ? 'You are all caught up.'
              : '$unread unread',
        ),
        if (snapshot.state != NotificationSyncState.synchronized) ...[
          _NotificationSyncBanner(snapshot: snapshot),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (items.isEmpty)
          const EmptyState(
            icon: Icons.notifications_none_rounded,
            title: 'No alerts yet',
            message:
                'Challenges, results and membership updates will show up here.',
          ),
        if (today.isNotEmpty) ...[
          const _GroupLabel('Today'),
          _NotificationGroup(items: today, now: now),
        ],
        if (earlier.isNotEmpty) ...[
          if (today.isNotEmpty) const SizedBox(height: AppSpacing.xl),
          const _GroupLabel('Earlier'),
          _NotificationGroup(items: earlier, now: now),
        ],
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.only(
          left: AppSpacing.xs,
          bottom: AppSpacing.sm,
        ),
        child: Text(
          text.toUpperCase(),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}

class _NotificationGroup extends StatelessWidget {
  const _NotificationGroup({required this.items, required this.now});

  final List<AppNotification> items;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(indent: 72),
            _NotificationTile(notification: items[i], now: now),
          ],
        ],
      ),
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
    final saved = snapshot.lastSyncedAt;
    return Callout(
      icon: Icons.sync_problem_outlined,
      tone: snapshot.state == NotificationSyncState.rejected
          ? StatusTone.danger
          : StatusTone.warning,
      title: message,
      message: saved == null
          ? 'Pull down to try again.'
          : 'Last saved ${friendlyDateTime(saved)}. Pull down to try again.',
    );
  }
}

/// Icon and tone for an alert, from the words in its title. Alerts carry
/// no type field, so this is presentation only.
(IconData, StatusTone) _visualFor(AppNotification notification) {
  final text = '${notification.title} ${notification.body}'.toLowerCase();
  bool has(List<String> words) => words.any(text.contains);
  if (has(['dispute'])) return (Icons.gavel_rounded, StatusTone.danger);
  if (has(['result', 'score', 'confirm'])) {
    return (Icons.scoreboard_outlined, StatusTone.success);
  }
  if (has(['reminder', 'today', 'tomorrow'])) {
    return (Icons.alarm_rounded, StatusTone.warning);
  }
  if (has(['challenge', 'match'])) {
    return (Icons.sports_tennis_rounded, StatusTone.success);
  }
  if (has(['payment', 'membership', 'join', 'approved', 'registration'])) {
    return (Icons.card_membership_rounded, StatusTone.info);
  }
  if (has(['announcement', 'notice'])) {
    return (Icons.campaign_outlined, StatusTone.info);
  }
  return (Icons.notifications_none_rounded, StatusTone.neutral);
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.now});

  final AppNotification notification;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (icon, tone) = _visualFor(notification);
    final unread = !notification.isRead;
    return Semantics(
      container: true,
      label: unread ? 'Unread' : null,
      child: Container(
        color: unread
            ? colors.primaryContainer.withValues(alpha: 0.18)
            : Colors.transparent,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(icon: icon, tone: tone, size: 40),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 15,
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        friendlyAgo(notification.createdAt, now: now),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    notification.body,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (unread) ...[
              const SizedBox(width: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
