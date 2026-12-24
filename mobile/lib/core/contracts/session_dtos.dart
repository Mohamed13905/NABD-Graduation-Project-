import 'enums.dart';
import 'json.dart';

/// The signed-in user, from `GET /me` and every sign-in answer.
class UserDto {
  UserDto.fromJson(this.json)
    : id = json.read('id'),
      name = json.text('name'),
      email = json.read('email'),
      role = parseWire(UserRole.values, json.read('role')),
      patientId = json.read('patientId'),
      doctorId = json.read('doctorId'),
      specialtyKeys = json.strings('specialtyKeys'),
      canUsePhysicalTherapy = json.read('canUsePhysicalTherapy');

  /// As received, for the offline copy.
  final Json json;
  final String id;
  final LocalizedText name;
  final String email;
  final UserRole role;
  final String? patientId;
  final String? doctorId;
  final List<String> specialtyKeys;

  /// True for patients with a confirmed or completed physical therapy visit, and for physical therapists.
  /// Smart Physical Therapy is shown only when this is true. The server checks again on every request.
  final bool canUsePhysicalTherapy;
}

/// The answer to `login`, `verify-otp`, `login-code/verify` and `refresh`.
/// The refresh token is not here: it arrives as the `nabd_refresh` cookie.
class SessionDto {
  SessionDto.fromJson(Json j)
    : accessToken = j.read('accessToken'),
      expiresAt = j.utc('expiresAt'),
      user = j.object('user', UserDto.fromJson);

  final String accessToken;
  final DateTime expiresAt;
  final UserDto user;
}
