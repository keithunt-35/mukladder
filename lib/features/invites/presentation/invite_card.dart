import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/platform/device_actions.dart';
import '../../../app/theme/app_tokens.dart';
import '../domain/join_link.dart';

/// Admin card that shows a QR code new players scan to open sign-up.
class InviteCard extends ConsumerWidget {
  const InviteCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.qr_code_2),
        title: const Text('Invite players'),
        subtitle: const Text(
          'Show a QR code at the courts. Scanning it opens account sign-up.',
        ),
        trailing: FilledButton.tonal(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const JoinQrDialog(),
          ),
          child: const Text('Show'),
        ),
      ),
    );
  }
}

class JoinQrDialog extends ConsumerWidget {
  const JoinQrDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A plain Dialog: AlertDialog measures intrinsic widths, which the QR
    // painter (a LayoutBuilder) cannot report.
    final theme = Theme.of(context);
    return Dialog(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Scan to join', style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.lg),
            Semantics(
              label: 'QR code that opens MUKLadder sign-up',
              child: Container(
                // QR codes need a light background and quiet zone to scan.
                color: Colors.white,
                padding: const EdgeInsets.all(AppSpacing.md),
                child: SizedBox.square(
                  dimension: 220,
                  child: QrImageView(
                    data: joinLink,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'Players need MUKLadder installed. After signing up they '
              'request to join and report their payment as usual.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              children: [
                TextButton.icon(
                  onPressed: () => ref
                      .read(deviceActionsProvider)
                      .shareText(
                        joinInviteText,
                        subject: 'Join the MUK Tennis Ladder',
                      ),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share link'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
