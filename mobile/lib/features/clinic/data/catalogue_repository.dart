import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/contracts/json.dart';
import '../../../core/network/api_client.dart';

/// What the clinic offers. Everyone may read it.
class CatalogueRepository {
  CatalogueRepository(this._api);

  final ApiClient _api;

  Future<List<SpecialtyDto>> specialties() => _api.get('/specialties', (j) => parseList(j, SpecialtyDto.fromJson));

  Future<List<BranchDto>> branches() => _api.get('/branches', (j) => parseList(j, BranchDto.fromJson));

  /// Of one specialty, or all.
  Future<List<DoctorDto>> doctors([String? specialtyKey]) =>
      _api.get('/doctors', (j) => parseList(j, DoctorDto.fromJson), query: {'specialtyKey': ?specialtyKey});
}
