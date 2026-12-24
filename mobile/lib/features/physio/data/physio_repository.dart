import 'package:flutter/foundation.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/json.dart';
import '../../../core/contracts/physio_dtos.dart';
import '../../../core/contracts/session_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/session_manager.dart';

/// Smart Physical Therapy, under /api/physio. The server refuses patients without a physical therapy booking
/// and doctors of other specialties.
class PhysioRepository {
  PhysioRepository(this._api, this._session);

  /// The server's limit for one session.
  static const maxMeasurements = 2000;

  final ApiClient _api;
  final SessionManager _session;
  final _changes = ValueNotifier(0);

  /// Changes whenever exercises or sessions did.
  Listenable get changes => _changes;

  void refresh() => _changes.value++;

  /// Asks the server again whether this user may use Smart Physical Therapy. Offline, the last answer stays.
  Future<void> refreshAccess() async {
    try {
      await _session.updateUser(await _api.get('/me', (j) => UserDto.fromJson(j as Json)));
    } on ApiFailure {
      // The server checks each request anyway.
    }
  }

  Future<List<ExerciseDto>> exercises() => _api.get('/physio/exercises', (j) => parseList(j, ExerciseDto.fromJson));

  /// Patients get their own, and therapists all they may see. Newest first.
  Future<List<ExercisePrescriptionDto>> prescriptions() =>
      _api.get('/physio/prescriptions', (j) => parseList(j, ExercisePrescriptionDto.fromJson));

  Future<List<PhysioSessionDto>> sessions() => _api.get('/physio/sessions', (j) => parseList(j, PhysioSessionDto.fromJson));

  /// Saves a finished session. Only angles are sent, never images.
  /// The server cannot recognise a repeated call, so check [sessions] before trying again.
  Future<void> log({
    required String prescriptionId,
    required int setsDone,
    required int repsDone,
    required int painLevel,
    TrackingEngine engine = TrackingEngine.manual,
    List<RepMeasurement> measurements = const [],
  }) async {
    await _api.post(
      '/physio/sessions',
      noBody,
      body: {
        'prescriptionId': prescriptionId,
        'engine': engine.wire,
        'setsDone': setsDone,
        'repsDone': repsDone,
        'painLevel': painLevel,
        'measurements': [for (final m in measurements.take(maxMeasurements)) m.toJson()],
      },
    );
    refresh();
  }

  /// Therapists only.
  Future<void> prescribe({required String patientId, required String exerciseKey, required int sets, required int reps}) async {
    await _api.post(
      '/physio/prescriptions',
      noBody,
      body: {'patientId': patientId, 'exerciseKey': exerciseKey, 'sets': sets, 'reps': reps},
    );
    refresh();
  }

  /// Therapists only.
  Future<void> confirm(String sessionId, String comment) async {
    await _api.post('/physio/sessions/$sessionId/confirm', noBody, body: {'comment': comment.trim().isEmpty ? null : comment.trim()});
    refresh();
  }

  /// The doctor's patients by name, at most 500.
  Future<List<PatientItemDto>> patients() async {
    final all = <PatientItemDto>[];
    for (var page = 1; page <= 10; page++) {
      final (items, total) = await _api.get(
        '/patients',
        (j) => (parseList((j as Json)['items'], PatientItemDto.fromJson), j.read<int>('total')),
        query: {'page': page},
      );
      all.addAll(items);
      if (items.isEmpty || all.length >= total) break;
    }
    return all;
  }

  void dispose() => _changes.dispose();
}
