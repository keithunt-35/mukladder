import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'status_labels.dart';

/// Compact coloured status pill. Always shows text so status never depends
/// on colour alone.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final StatusLabel status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = _colorsFor(context, status.tone);
    return Semantics(
      label: 'Status: ${status.text}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppRadii.chipRadius,
        ),
        child: Text(
          status.text,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  static (Color, Color) _colorsFor(BuildContext context, StatusTone tone) {
    final colors = Theme.of(context).colorScheme;
    final isLight = Theme.of(context).brightness == Brightness.light;
    return switch (tone) {
      StatusTone.neutral => (
        colors.surfaceContainerHighest,
        colors.onSurfaceVariant,
      ),
      StatusTone.info => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      StatusTone.success => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      StatusTone.warning =>
        isLight
            ? (AppColors.warningLight, AppColors.onWarningLight)
            : (AppColors.warningDark, AppColors.onWarningDark),
      StatusTone.danger => (colors.errorContainer, colors.onErrorContainer),
    };
  }
}
