import 'package:flutter/foundation.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/contracts/json.dart';
import '../../../core/network/api_client.dart';

/// The doctor's AI review items, under /api/reviews. The server shows only the doctor's own specialties.
class ReviewRepository {
  ReviewRepository(this._api);

  final ApiClient _api;
  final _changes = ValueNotifier(0);
  final _emergency = ValueNotifier<String?>(null);

  /// Changes after each action, here or by another doctor.
  Listenable get changes => _changes;

  /// The conversation of a new emergency in the doctor's specialties, until [emergencyShown].
  ValueListenable<String?> get emergency => _emergency;

  void emergencyShown() => _emergency.value = null;

  /// Something changed on the server. Screens read it again.
  void refresh({String? emergencyId}) {
    _changes.value++;
    if (emergencyId != null) _emergency.value = emergencyId;
  }

  /// Waiting items first, the most urgent and then the oldest at the top. At most 200.
  Future<List<ReviewDto>> list([ConversationStatus? status]) =>
      _api.get('/reviews', (j) => parseList(j, ReviewDto.fromJson), query: {'status': ?status?.wire});

  /// With the transcript.
  Future<ReviewDto> get(String id) => _api.get('/reviews/$id', _parse);

  /// One of the three decisions. [text] is the response for [ReviewAction.edit] and the reason for
  /// [ReviewAction.requestAppointment]. [rowVersion] is the version the doctor saw; the server refuses an old one.
  Future<ReviewDto> decide(String id, String rowVersion, ReviewAction action, {String? text}) async {
    final (path, extra) = switch (action) {
      ReviewAction.confirm => ('confirm', const <String, String?>{}),
      ReviewAction.edit => ('edit', {'response': text}),
      ReviewAction.requestAppointment => ('request-appointment', {'reason': text}),
    };
    final review = await _api.post('/reviews/$id/$path', _parse, body: {'rowVersion': rowVersion, ...extra});
    _changes.value++;
    return review;
  }

  /// Says that someone has seen the emergency. This is not a decision.
  Future<void> acknowledge(String id) async {
    await _api.post('/emergencies/$id/acknowledge', noBody);
    _changes.value++;
  }

  void dispose() {
    _changes.dispose();
    _emergency.dispose();
  }

  static ReviewDto _parse(dynamic j) => ReviewDto.fromJson(j as Json);
}
