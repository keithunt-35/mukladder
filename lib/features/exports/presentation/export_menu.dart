import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/platform/device_actions.dart';
import '../../ladder/application/ranking_providers.dart';
import '../application/export_providers.dart';
import '../domain/csv_export.dart';

enum ExportKind { standings, members, matches }

/// App-bar menu that shares spreadsheet (CSV) exports.
class ExportMenuButton extends ConsumerWidget {
  const ExportMenuButton({this.kinds = ExportKind.values, super.key});

  final List<ExportKind> kinds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<ExportKind>(
      tooltip: 'Export to spreadsheet',
      icon: const Icon(Icons.file_download_outlined),
      onSelected: (kind) => _export(context, ref, kind),
      itemBuilder: (context) => [
        for (final kind in kinds)
          PopupMenuItem(
            value: kind,
            child: Text(switch (kind) {
              ExportKind.standings => 'Standings (CSV)',
              ExportKind.members => 'Members and payments (CSV)',
              ExportKind.matches => 'Matches and results (CSV)',
            }),
          ),
      ],
    );
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    ExportKind kind,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final now = DateTime.now();
    // Keep the ranking stream alive while reading it, even if no screen is
    // currently listening (Riverpod pauses unlistened providers).
    final rankingSubscription = ref.listenManual(rankingProvider, (_, _) {});
    try {
      final table = switch (kind) {
        ExportKind.standings => standingsCsv(
          await ref
              .read(rankingProvider.future)
              .timeout(const Duration(seconds: 15)),
          now: now,
        ),
        ExportKind.members => membersCsv(
          await ref.read(adminExportRepositoryProvider).members(),
          now: now,
        ),
        ExportKind.matches => matchesCsv(
          await ref.read(adminExportRepositoryProvider).matches(),
          now: now,
        ),
      };
      await ref
          .read(deviceActionsProvider)
          .shareFile(
            bytes: table.toBytes(),
            fileName: table.fileName,
            mimeType: 'text/csv',
            subject: table.fileName,
          );
    } on Exception catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not build the export. Check your connection.'),
        ),
      );
    } finally {
      rankingSubscription.close();
    }
  }
}
