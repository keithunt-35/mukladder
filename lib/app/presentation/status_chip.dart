import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'status_labels.dart';
import 'ui_kit.dart';

/// Compact coloured status pill with a leading dot. Always shows text so
/// status never depends on colour alone.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final StatusLabel status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context, status.tone);
    return Semantics(
      label: 'Status: ${status.text}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + AppSpacing.xxs,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppRadii.pillRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
            Flexible(
              child: Text(
                status.text,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
