import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mukladder/features/admin/application/admin_registration_providers.dart';
import 'package:mukladder/features/admin/data/announcement_repository.dart';
import 'package:mukladder/features/admin/presentation/announcement_card.dart';

class _FailingRepository implements AnnouncementRepository {
  @override
  Future<int> send({required String title, required String body}) async =>
      throw StateError('Only the Ladder Admin can send announcements.');
}

Widget _host(AnnouncementRepository repository) => ProviderScope(
  overrides: [announcementRepositoryProvider.overrideWithValue(repository)],
  child: const MaterialApp(home: Scaffold(body: AnnouncementCard())),
);

void main() {
  testWidgets('Admin sends an announcement to members', (tester) async {
    final repository = InMemoryAnnouncementRepository();
    await tester.pumpWidget(_host(repository));

    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to members'));
    await tester.pump();
    expect(find.text('Add a title and a message.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Courts closed',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Message'),
      ' No matches on Saturday. ',
    );
    await tester.tap(find.text('Send to members'));
    await tester.pumpAndSettle();

    expect(repository.sent.single, (
      'Courts closed',
      'No matches on Saturday.',
    ));
    expect(find.text('Announcement sent to 1 member.'), findsOneWidget);
  });

  testWidgets('shows the server error and keeps the dialog open', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_FailingRepository()));
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Hi');
    await tester.enterText(find.widgetWithText(TextField, 'Message'), 'Hello');
    await tester.tap(find.text('Send to members'));
    await tester.pumpAndSettle();

    expect(
      find.text('Only the Ladder Admin can send announcements.'),
      findsOneWidget,
    );
    expect(find.text('New announcement'), findsOneWidget);
  });
}
