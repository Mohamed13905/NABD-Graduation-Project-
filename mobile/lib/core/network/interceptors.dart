import 'dart:io';

import 'package:dio/dio.dart';

import '../error/api_failure.dart';
import '../session/session_manager.dart';
import '../storage/local_store.dart';

/// Set in [Options.extra] for calls that never carry a token.
const anonymousCall = 'anonymous';
const _retried = 'retried';

/// Tells the server which clinic a visitor chose. For signed-in users the token decides.
///
/// A request may set the header itself, and an empty one asks for the server's default clinic.
class ClinicInterceptor extends Interceptor {
  ClinicInterceptor(this._store, this._defaultSlug);

  static const header = 'X-NABD-Clinic';
  final LocalStore _store;
  final String _defaultSlug;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final slug = options.headers.remove(header) as String? ?? _store.clinicSlug ?? _defaultSlug;
    if (slug.isNotEmpty) options.headers[header] = slug;
    handler.next(options);
  }
}

/// Carries the refresh token, which the server only sends and reads as a cookie on /api/auth.
///
/// The cookie is marked Secure, so a normal cookie jar would drop it on http://10.0.2.2 during development.
/// Release builds always use https, see AppConfig.
class RefreshCookieInterceptor extends Interceptor {
  RefreshCookieInterceptor(this._store);

  static const cookieName = 'nabd_refresh';
  final LocalStore _store;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _store.refreshToken;
    if (_isAuth(options) && token != null) options.headers['Cookie'] = '$cookieName=$token';
    handler.next(options);
  }

  @override
  Future<void> onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) async {
    await _keep(response);
    handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response case final response?) await _keep(response);
    handler.next(err);
  }

  bool _isAuth(RequestOptions options) => options.path.startsWith('/auth/');

  Future<void> _keep(Response<dynamic> response) async {
    if (!_isAuth(response.requestOptions)) return;
    for (final header in response.headers['set-cookie'] ?? const <String>[]) {
      final cookie = Cookie.fromSetCookieValue(header);
      if (cookie.name == cookieName) await _store.setRefreshToken(cookie.value.isEmpty ? null : cookie.value);
    }
  }
}

/// Adds the access token. A 401 gets one new token and one more try.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._session, this._dio);

  final SessionManager _session;
  final Dio _dio;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.extra[anonymousCall] == true) return handler.next(options);
    try {
      final token = await _session.accessToken();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    } on ApiFailure catch (e) {
      handler.reject(DioException(requestOptions: options, error: e));
    }
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final sent = options.headers['Authorization'];
    if (err.response?.statusCode != 401 || sent == null || options.extra[_retried] == true) return handler.next(err);
    try {
      // Another request may already have renewed the token.
      final renewed = _session.currentToken != null && sent != 'Bearer ${_session.currentToken}';
      if (!renewed && !await _session.refresh()) return handler.next(err);
      options.extra[_retried] = true;
      // A form can be read only once.
      if (options.data case final FormData form) options.data = form.clone();
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on ApiFailure catch (e) {
      handler.next(DioException(requestOptions: options, error: e));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
