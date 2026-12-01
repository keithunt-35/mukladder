import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/admin_registration_providers.dart';
import '../data/announcement_repository.dart';

/// Lets the Ladder Admin notify every approved member at once.
class AnnouncementCard extends ConsumerWidget {
  const AnnouncementCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.campaign_outlined),
        title: const Text('Announcements'),
        subtitle: const Text(
          'Send a notice to every approved member, such as court closures.',
        ),
        trailing: FilledButton.tonal(
          onPressed: () => _compose(context, ref),
          child: const Text('New'),
        ),
      ),
    );
  }

  Future<void> _compose(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final count = await showDialog<int>(
      context: context,
      builder: (_) => _AnnouncementDialog(
        repository: ref.read(announcementRepositoryProvider),
      ),
    );
    if (count != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Announcement sent to $count '
            '${count == 1 ? 'member' : 'members'}.',
          ),
        ),
      );
    }
  }
}

class _AnnouncementDialog extends StatefulWidget {
  const _AnnouncementDialog({required this.repository});

  final AnnouncementRepository repository;

  @override
  State<_AnnouncementDialog> createState() => _AnnouncementDialogState();
}

class _AnnouncementDialogState extends State<_AnnouncementDialog> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _title.text.trim();
    final body = _body.text.trim();
    if (title.isEmpty || body.isEmpty) {
      setState(() => _error = 'Add a title and a message.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final count = await widget.repository.send(title: title, body: body);
      if (mounted) Navigator.of(context).pop(count);
    } on StateError catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New announcement'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              maxLength: announcementTitleMax,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              controller: _body,
              maxLength: announcementBodyMax,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Message'),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: Text(_sending ? 'Sending…' : 'Send to members'),
        ),
      ],
    );
  }
}
