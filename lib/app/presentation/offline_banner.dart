import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Thin strip shown while the phone has no connection.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: colors.inverseSurface,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.page,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 18,
                color: colors.onInverseSurface,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  "You're offline. You can browse saved data; changes sync "
                  'when you reconnect.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onInverseSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
