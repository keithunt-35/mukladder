import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/app/platform/device_actions.dart';
import 'package:mukladder/features/exports/application/export_providers.dart';
import 'package:mukladder/features/exports/data/admin_export_repository.dart';
import 'package:mukladder/features/exports/presentation/export_menu.dart';
import 'package:mukladder/features/ladder/application/ranking_providers.dart';
import 'package:mukladder/features/ladder/domain/ranking_entry.dart';
import 'package:mukladder/features/players/domain/player.dart';

class _RecordingActions extends DeviceActions {
  final files = <(String, String, List<int>)>[];

  @override
  Future<void> shareFile({
    required List<int> bytes,
    required String fileName,
    required String mimeType,
    String? subject,
  }) async {
    files.add((fileName, mimeType, bytes));
  }
}

void main() {
  testWidgets('shares the standings as a CSV file', (tester) async {
    final actions = _RecordingActions();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceActionsProvider.overrideWithValue(actions),
          adminExportRepositoryProvider.overrideWithValue(
            const EmptyAdminExportRepository(),
          ),
          rankingProvider.overrideWith(
            (ref) => Stream.value(const [
              RankingEntry(
                position: 1,
                player: Player(id: 'a', displayName: 'Ann'),
              ),
            ]),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: const [
                ExportMenuButton(kinds: [ExportKind.standings]),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Export to spreadsheet'));
    await tester.pumpAndSettle();
    expect(find.text('Members and payments (CSV)'), findsNothing);
    await tester.tap(find.text('Standings (CSV)'));
    await tester.pumpAndSettle();

    final (name, mime, bytes) = actions.files.single;
    expect(name, startsWith('mukladder-standings-'));
    expect(mime, 'text/csv');
    expect(String.fromCharCodes(bytes.skip(3)), contains('1,Ann'));
  });
}
