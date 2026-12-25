import 'package:flutter/material.dart';

import '../../../app/presentation/status_labels.dart';
import '../../../app/presentation/ui_kit.dart';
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
            (constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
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
    final (warningBackground, warningForeground) = toneColors(
      context,
      StatusTone.warning,
    );
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.cardRadius,
        side: BorderSide(
          color: highlight ? warningForeground : colors.outlineVariant,
          width: highlight ? 1.5 : 1,
        ),
      ),
      child: Semantics(
        container: true,
        label:
            '${stat.title}: ${stat.value}'
            '${stat.caption == null ? '' : '. ${stat.caption}'}'
            '${highlight ? '. Needs action' : ''}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconTile(
                    icon: stat.icon,
                    size: 36,
                    tone: highlight ? StatusTone.warning : StatusTone.success,
                  ),
                  const Spacer(),
                  if (highlight)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: warningBackground,
                        borderRadius: AppRadii.pillRadius,
                      ),
                      child: Text(
                        'To do',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: warningForeground,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                stat.value,
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(stat.title, style: theme.textTheme.titleSmall),
              if (stat.caption != null)
                Text(
                  stat.caption!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
