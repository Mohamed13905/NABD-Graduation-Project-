import '../../../core/contracts/json.dart';
import '../../../core/contracts/session_dtos.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/storage/local_store.dart';

enum CodePurpose { confirmEmail, resetPassword }

/// An emailed code the user has not entered yet.
class PendingCode {
  const PendingCode({required this.challengeId, required this.email, required this.sentAt});

  PendingCode.fromJson(Json j) : challengeId = j.read('challengeId'), email = j.read('email'), sentAt = j.utc('sentAt');

  /// The server ignores a request for a new code before this much time has passed.
  static const resendDelay = Duration(seconds: 60);

  final String challengeId;
  final String email;
  final DateTime sentAt;

  Json toJson() => {'challengeId': challengeId, 'email': email, 'sentAt': sentAt.toUtc().toIso8601String()};

  /// Never more than the full delay, even when the phone's clock was changed.
  Duration waitAt(DateTime now) {
    final wait = sentAt.add(resendDelay).difference(now);
    return wait > resendDelay ? resendDelay : (wait.isNegative ? Duration.zero : wait);
  }
}

/// Sign-in, sign-up and password reset, under /api/auth.
class AuthRepository {
  AuthRepository(this._api, this._session, this._store, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// A code left for longer than this is forgotten.
  static const _keep = Duration(hours: 1);

  final ApiClient _api;
  final SessionManager _session;
  final LocalStore _store;
  final DateTime Function() _now;

  Future<void> login(String email, String password) => _signIn('/auth/login', {'email': email.trim(), 'password': password});

  /// Creates a patient account and sends a code. The answer is the same when the email already has an account.
  Future<void> register({
    required String name,
    required String email,
    required String password,
    required DateTime dateOfBirth,
    required String gender,
  }) {
    String two(int n) => '$n'.padLeft(2, '0');
    return _request(CodePurpose.confirmEmail, '/auth/register', {
      'nameEn': name.trim(),
      'nameAr': name.trim(),
      'email': email.trim(),
      'password': password,
      // The chosen day as it is, never moved by a time zone.
      'dateOfBirth': '${'${dateOfBirth.year}'.padLeft(4, '0')}-${two(dateOfBirth.month)}-${two(dateOfBirth.day)}',
      'gender': gender,
    });
  }

  Future<void> confirmEmail(String code) async {
    final pending = this.pending(CodePurpose.confirmEmail)!;
    await _signIn('/auth/verify-otp', {'challengeId': pending.challengeId, 'code': code});
    await cancel(CodePurpose.confirmEmail);
  }

  Future<void> requestReset(String email) => _request(CodePurpose.resetPassword, '/auth/forgot-password', {'email': email.trim()});

  Future<void> resetPassword(String code, String newPassword) async {
    final pending = this.pending(CodePurpose.resetPassword)!;
    await _api.post(
      '/auth/reset-password',
      noBody,
      body: {'challengeId': pending.challengeId, 'code': code, 'newPassword': newPassword},
      anonymous: true,
    );
    await cancel(CodePurpose.resetPassword);
  }

  /// The code to go on with, also after the app was closed.
  PendingCode? pending(CodePurpose purpose) {
    final json = _store.pendingCode(purpose.name);
    if (json == null) return null;
    final pending = PendingCode.fromJson(json);
    return _now().difference(pending.sentAt) > _keep ? null : pending;
  }

  /// Sends a new code for the same challenge. The old one stops working.
  Future<void> resend(CodePurpose purpose) async {
    final pending = this.pending(purpose)!;
    await _api.post('/auth/resend-otp', noBody, body: {'challengeId': pending.challengeId}, anonymous: true);
    await _keepCode(purpose, pending.challengeId, pending.email);
  }

  Future<void> cancel(CodePurpose purpose) => _store.setPendingCode(purpose.name, null);

  Future<void> _signIn(String path, Json body) async =>
      _session.start(await _api.post(path, (j) => SessionDto.fromJson(j as Json), body: body, anonymous: true));

  Future<void> _request(CodePurpose purpose, String path, Json body) async {
    final id = await _api.post(path, (j) => (j as Json).read<String>('challengeId'), body: body, anonymous: true);
    await _keepCode(purpose, id, body['email'] as String);
  }

  Future<void> _keepCode(CodePurpose purpose, String challengeId, String email) =>
      _store.setPendingCode(purpose.name, PendingCode(challengeId: challengeId, email: email, sentAt: _now()).toJson());
}
