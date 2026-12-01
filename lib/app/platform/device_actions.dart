import 'dart:typed_data';

import 'package:add_2_calendar/add_2_calendar.dart' as calendar;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/challenges/domain/match_calendar_entry.dart';

/// Hands work to other apps on the phone (calendar, share sheet).
///
/// Kept behind a provider so widget tests can replace it.
class DeviceActions {
  const DeviceActions();

  /// Opens the phone's calendar app with the match filled in. Returns false
  /// when no calendar app could take the event.
  Future<bool> addToCalendar(MatchCalendarEntry entry) {
    return calendar.Add2Calendar.addEvent2Cal(
      calendar.Event(
        title: entry.title,
        description: entry.description,
        startDate: entry.start,
        endDate: entry.end,
        allDay: true,
      ),
    );
  }

  /// Opens the share sheet with plain text.
  Future<void> shareText(String text, {String? subject}) async {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  }

  /// Opens the share sheet with a file built in memory.
  Future<void> shareFile({
    required List<int> bytes,
    required String fileName,
    required String mimeType,
    String? subject,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(bytes),
            name: fileName,
            mimeType: mimeType,
          ),
        ],
        fileNameOverrides: [fileName],
        subject: subject,
      ),
    );
  }
}

final deviceActionsProvider = Provider<DeviceActions>(
  (ref) => const DeviceActions(),
);
