import 'package:flutter/foundation.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/json.dart';
import '../../../core/contracts/physio_dtos.dart';
import '../../../core/contracts/record_dtos.dart';
import '../../../core/network/api_client.dart';

typedef MedicationDraft = ({String name, String dosage, String frequency, String duration, String instructions});
typedef TestDraft = ({String name, DocumentKind kind});

/// The doctor's patients and their records. The server gives only what belongs to the doctor's specialties.
class PatientRepository {
  PatientRepository(this._api);

  final ApiClient _api;
  final _changes = ValueNotifier(0);

  /// Changes after a new prescription or comment.
  Listenable get changes => _changes;

  /// The first 50 by name, and how many there are in all.
  Future<(List<PatientItemDto>, int total)> search(String name) => _api.get(
    '/patients',
    (j) => (parseList((j as Json)['items'], PatientItemDto.fromJson), j.read<int>('total')),
    query: {if (name.trim().isNotEmpty) 'search': name.trim()},
  );

  Future<ProfileDto> get(String id) => _api.get('/patients/$id', (j) => ProfileDto.fromJson(j as Json));

  /// Newest first.
  Future<List<PrescriptionDto>> prescriptions(String patientId) =>
      _api.get('/prescriptions', (j) => parseList(j, PrescriptionDto.fromJson), query: {'patientId': patientId});

  /// Newest first.
  Future<List<DocumentDto>> documents(String patientId) =>
      _api.get('/documents', (j) => parseList(j, DocumentDto.fromJson), query: {'patientId': patientId});

  /// The patient sees it at once. The server cannot recognise a repeated call, so check [prescriptions] before trying again.
  Future<void> prescribe({
    required String patientId,
    required String specialtyKey,
    required String diagnosis,
    required String notes,
    required List<MedicationDraft> medications,
    required List<TestDraft> tests,
  }) async {
    String? orNull(String text) => text.trim().isEmpty ? null : text.trim();
    await _api.post(
      '/prescriptions',
      noBody,
      body: {
        'patientId': patientId,
        'specialtyKey': specialtyKey,
        'diagnosis': diagnosis.trim(),
        'notes': orNull(notes),
        'medications': [
          for (final m in medications)
            {
              'name': m.name.trim(),
              'dosage': m.dosage.trim(),
              'frequency': m.frequency.trim(),
              'duration': orNull(m.duration),
              'instructions': orNull(m.instructions),
            },
        ],
        'tests': [
          for (final t in tests) {'name': t.name, 'kind': t.kind.wire},
        ],
      },
    );
    _changes.value++;
  }

  /// The doctor's comment on a file. The patient is told.
  Future<void> comment(String documentId, String text) async {
    await _api.post('/documents/$documentId/review', noBody, body: {'comment': text.trim()});
    _changes.value++;
  }

  void dispose() => _changes.dispose();
}
