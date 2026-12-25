import 'package:flutter/foundation.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/json.dart';
import '../../../core/contracts/queue_dtos.dart';
import '../../../core/network/api_client.dart';

/// What a doctor can do with one patient in the line. The names are the server's.
enum QueueStep { call, finish, skip }

/// Today's line at the clinic.
class QueueRepository {
  QueueRepository(this._api);

  final ApiClient _api;
  final _changes = ValueNotifier(0);

  /// Changes whenever the line moved.
  Listenable get changes => _changes;

  void refresh() => _changes.value++;

  /// The patient's ticket today, or null before check-in. With more than one visit, the one still open comes first.
  Future<MyTicketDto?> mine() async {
    final all = await _api.get('/queue/mine', (j) => parseList(j, MyTicketDto.fromJson));
    return all.where((t) => t.status == QueueStatus.waiting || t.status == QueueStatus.inConsultation).firstOrNull ?? all.lastOrNull;
  }

  /// Gives the patient a number, from one hour before the visit. Doing it again keeps the same number.
  Future<void> checkIn(String appointmentId) => _change('/queue/check-in', {'appointmentId': appointmentId});

  /// The signed-in doctor's line, by number.
  Future<List<QueueEntryDto>> line() => _api.get('/queue', (j) => parseList(j, QueueEntryDto.fromJson));

  /// Calls the lowest waiting number. The server knows the doctor.
  Future<void> callNext() => _change('/queue/next', {'doctorId': null});

  /// Finishing also completes the visit.
  Future<void> move(String id, QueueStep step) => _change('/queue/$id/${step.name}');

  /// Also after a refusal, because the line has then changed since it was read.
  Future<void> _change(String path, [Json? body]) => _api.post(path, noBody, body: body).whenComplete(refresh);

  void dispose() => _changes.dispose();
}
