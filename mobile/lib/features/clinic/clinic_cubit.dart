import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/config/app_config.dart';
import '../../core/contracts/clinic_dtos.dart';
import '../../core/contracts/json.dart';
import '../../core/error/api_failure.dart';
import '../../core/network/api_client.dart';
import '../../core/network/interceptors.dart';
import '../../core/storage/local_store.dart';
import '../../core/theme/brand.dart';

/// The clinic the app belongs to now, with its name, logo and colours. Null until one is known.
class ClinicCubit extends Cubit<ClinicDto?> {
  ClinicCubit(this._api, this._store, this._config) : super(_store.clinic == null ? null : ClinicDto.fromJson(_store.clinic!));

  final ApiClient _api;
  final LocalStore _store;
  final AppConfig _config;

  /// This build is made for one clinic, so users cannot change it.
  bool get isFixed => _config.clinicSlug.isNotEmpty;

  bool get isChosen => isFixed || _store.clinicSlug != null;

  /// Looks a clinic up by its code. An empty code is the server's default clinic.
  Future<ClinicDto> find(String slug) => _api.get(
    '/clinic',
    (j) {
      final clinic = ClinicDto.fromJson(j as Json);
      // Throws here, as a bad response, rather than later while drawing.
      brandOf(clinic);
      return clinic;
    },
    headers: {ClinicInterceptor.header: slug},
    anonymous: true,
  );

  Future<void> choose(ClinicDto clinic) async {
    await _store.setClinic(clinic.slug, clinic.json);
    emit(clinic);
  }

  /// At startup: brings the name and colours up to date.
  Future<void> refresh() async {
    if (!isChosen) return;
    try {
      // The build's own clinic wins over one saved by an earlier build.
      await choose(await find(isFixed ? _config.clinicSlug : _store.clinicSlug!));
    } on ApiFailure {
      // Offline, or the clinic was closed. The saved copy stays, and signing in shows the reason.
    }
  }

  static Brand brandOf(ClinicDto? clinic) => clinic == null ? Brand.nabd : Brand.fromHex(clinic.primaryColor, clinic.secondaryColor);
}
