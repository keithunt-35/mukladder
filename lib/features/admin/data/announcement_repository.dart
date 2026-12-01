import 'package:cloud_functions/cloud_functions.dart';

/// Limits shared with the `sendAnnouncement` Cloud Function.
const announcementTitleMax = 80;
const announcementBodyMax = 500;

abstract interface class AnnouncementRepository {
  /// Sends to every approved member; returns how many received it.
  Future<int> send({required String title, required String body});
}

class FunctionsAnnouncementRepository implements AnnouncementRepository {
  FunctionsAnnouncementRepository({FirebaseFunctions? functions})
    : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  @override
  Future<int> send({required String title, required String body}) async {
    try {
      final response = await _functions
          .httpsCallable('sendAnnouncement')
          .call<Map<String, dynamic>>({'title': title, 'body': body});
      return (response.data['recipientCount'] as num?)?.toInt() ?? 0;
    } on FirebaseFunctionsException catch (error) {
      throw StateError(error.message ?? 'Could not send the announcement.');
    }
  }
}

/// Used off-device (tests, desktop demo).
class InMemoryAnnouncementRepository implements AnnouncementRepository {
  final sent = <(String, String)>[];

  @override
  Future<int> send({required String title, required String body}) async {
    sent.add((title, body));
    return 1;
  }
}
