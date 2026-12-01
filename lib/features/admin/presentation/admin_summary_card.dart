import 'package:flutter/material.dart';

import '../../../app/theme/app_tokens.dart';

/// One number on the Admin dashboard.
class AdminStat {
  const AdminStat({
    required this.title,
    required this.value,
    required this.icon,
    this.caption,
    this.needsAttention = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final String? caption;

  /// Highlights the tile when the Admin has something to do.
  final bool needsAttention;
}

/// Two-column grid of dashboard tiles (one column at large text sizes).
class AdminStatGrid extends StatelessWidget {
  const AdminStatGrid({required this.stats, super.key});

  final List<AdminStat> stats;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = constraints.maxWidth < 320 || scale > 1.5 ? 1 : 2;
        final width =
            (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final stat in stats)
              SizedBox(
                width: width,
                child: _StatTile(stat: stat),
              ),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.stat});

  final AdminStat stat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final highlight = stat.needsAttention;
    return Card(
      margin: EdgeInsets.zero,
      color: highlight ? colors.primaryContainer : null,
      child: Semantics(
        container: true,
        label:
            '${stat.title}: ${stat.value}'
            '${stat.caption == null ? '' : '. ${stat.caption}'}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                stat.icon,
                size: 20,
                color: highlight ? colors.onPrimaryContainer : colors.primary,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                stat.value,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: highlight ? colors.onPrimaryContainer : null,
                ),
              ),
              Text(
                stat.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: highlight ? colors.onPrimaryContainer : null,
                ),
              ),
              if (stat.caption != null)
                Text(
                  stat.caption!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: highlight
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
