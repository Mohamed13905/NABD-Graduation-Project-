import 'package:flutter/foundation.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/json.dart';
import '../../../core/contracts/record_dtos.dart';
import '../../../core/contracts/session_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/time/clinic_time.dart';

/// The patient's own details, prescriptions and files.
class RecordsRepository {
  RecordsRepository(this._api, this._session);

  final ApiClient _api;
  final SessionManager _session;
  final _changes = ValueNotifier(0);

  /// Changes with a new prescription, file or doctor's comment.
  Listenable get changes => _changes;

  void refresh() => _changes.value++;

  Future<ProfileDto> profile() => _api.get('/profile', (j) => ProfileDto.fromJson(j as Json));

  /// Replaces everything except insurance, which only the clinic may change.
  Future<void> saveProfile({
    required LocalizedText name,
    required DateTime dateOfBirth,
    required String phone,
    required String area,
    required String bloodType,
    required List<String> allergies,
    required List<String> chronic,
  }) async {
    String? orNull(String text) => text.trim().isEmpty ? null : text.trim();
    await _api.put(
      '/profile',
      noBody,
      body: {
        'nameEn': name.en,
        'nameAr': name.ar,
        'dateOfBirth': isoDay(dateOfBirth),
        'phone': orNull(phone),
        'area': orNull(area),
        'bloodType': orNull(bloodType),
        'allergies': allergies,
        'chronic': chronic,
      },
    );
    try {
      // The name is also on the home page.
      await _session.updateUser(await _api.get('/me', (j) => UserDto.fromJson(j as Json)));
    } on ApiFailure {
      // The profile is saved, and the name changes the next time the token is renewed.
    }
  }

  /// Newest first.
  Future<List<PrescriptionDto>> prescriptions() => _api.get('/prescriptions', (j) => parseList(j, PrescriptionDto.fromJson));

  /// Newest first.
  Future<List<DocumentDto>> documents() => _api.get('/documents', (j) => parseList(j, DocumentDto.fromJson));

  /// With [specialtyKey], every doctor of that specialty may open the file and the patient's record.
  Future<void> upload(PickedFile file, {required DocumentKind kind, String? specialtyKey, String note = ''}) async {
    await _api.post(
      '/documents',
      noBody,
      body: file.toForm({'kind': kind.wire, 'specialtyKey': ?specialtyKey, if (note.trim().isNotEmpty) 'note': note.trim()}),
    );
    refresh();
  }

  void dispose() => _changes.dispose();
}
