import 'package:flutter/foundation.dart';

import '../contracts/session_dtos.dart';
import '../error/api_failure.dart';
import '../storage/local_store.dart';

/// Keeps the user signed in. The access token stays in memory, and the refresh token in the encrypted box.
class SessionManager {
  SessionManager(this._store, {DateTime Function()? now}) : _now = now ?? DateTime.now {
    final cached = _store.user;
    if (_store.refreshToken != null && cached != null) _user.value = UserDto.fromJson(cached);
  }

  /// Renew this long before the token expires.
  static const _early = Duration(minutes: 1);

  final LocalStore _store;
  final DateTime Function() _now;
  final _user = ValueNotifier<UserDto?>(null);

  /// Set by createApiClient. Calls `POST /auth/refresh` and `POST /auth/logout`.
  late final Future<SessionDto> Function() requestRefresh;
  late final Future<void> Function() requestLogout;

  String? _token;
  DateTime? _expiresAt;
  Future<bool>? _refreshing;

  /// The signed-in user, or null. It changes to null when the session ends by itself.
  ValueListenable<UserDto?> get user => _user;

  String? get currentToken => _token;

  /// The last session ended by itself, not because the user signed out.
  bool get hasExpired => _expired;
  bool _expired = false;

  /// At startup: checks the saved session, and brings the user's name and access up to date.
  Future<void> restore() async {
    try {
      await accessToken();
    } on ApiFailure {
      // Offline. The saved user stays, and the next request tries again.
    }
  }

  /// Call with the answer to any sign-in request.
  Future<void> start(SessionDto session) async {
    _expired = false;
    _token = session.accessToken;
    _expiresAt = session.expiresAt;
    await _store.setUser(session.user.json);
    _user.value = session.user;
  }

  /// Brings the user's name and access up to date, from `GET /me`.
  Future<void> updateUser(UserDto user) async {
    // The answer may arrive after signing out.
    if (_user.value?.id != user.id) return;
    await _store.setUser(user.json);
    _user.value = user;
  }

  /// A token that is still valid, or null when nobody is signed in.
  /// Throws an [ApiFailure] when a new one is needed and the server cannot be reached.
  Future<String?> accessToken() async {
    if (_isValidFor(_early)) return _token;
    if (_store.refreshToken == null) return null;
    try {
      await refresh();
    } on ApiFailure {
      if (!_isValidFor(Duration.zero)) rethrow;
    }
    return _token;
  }

  /// Gets a new token, one request at a time. False means the session is over.
  Future<bool> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> signOut() async {
    // Let a running refresh finish, so logout ends the newest token.
    await _refreshing?.then<void>((_) {}, onError: (_) {});
    try {
      await requestLogout();
    } on ApiFailure {
      // Signed out here even when the server cannot be reached.
    }
    await _store.clearPrivate();
    _expired = false;
    _forget();
  }

  bool _isValidFor(Duration time) => _token != null && _expiresAt!.isAfter(_now().add(time));

  Future<bool> _refresh() async {
    if (_store.refreshToken == null) return false;
    try {
      await start(await requestRefresh());
      return true;
    } on ApiFailure catch (e) {
      // already_rotated: the server replaced this token but its answer never arrived. The old one cannot be used again.
      if (e.kind != FailureKind.unauthorized && e.code != 'token.already_rotated') rethrow;
      await _store.clearSession();
      _expired = true;
      _forget();
      return false;
    }
  }

  void _forget() {
    _token = null;
    _expiresAt = null;
    _user.value = null;
  }
}
