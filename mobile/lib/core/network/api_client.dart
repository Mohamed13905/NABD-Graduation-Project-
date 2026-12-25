import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../contracts/session_dtos.dart';
import '../contracts/json.dart';
import '../error/api_failure.dart';
import '../session/session_manager.dart';
import '../storage/local_store.dart';
import 'demo/demo_backend.dart';
import 'interceptors.dart';

/// Calls the backend under /api. Every failure is an [ApiFailure].
class ApiClient {
  ApiClient(this._dio);

  final Dio _dio;

  Future<T> get<T>(
    String path,
    T Function(dynamic json) parse, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    bool anonymous = false,
  }) => _send('GET', path, parse, query: query, headers: headers, anonymous: anonymous);

  /// [timeout] is how long to wait for the answer. AI chat needs more than a minute.
  Future<T> post<T>(String path, T Function(dynamic json) parse, {Object? body, bool anonymous = false, Duration? timeout}) =>
      _send('POST', path, parse, body: body, anonymous: anonymous, timeout: timeout);

  /// Downloads a file, such as `/files/{id}`.
  Future<Uint8List> bytes(String path) => _send('GET', path, (data) => data as Uint8List, responseType: ResponseType.bytes);

  Future<T> put<T>(String path, T Function(dynamic json) parse, {Object? body}) => _send('PUT', path, parse, body: body);

  Future<void> delete(String path) => _send('DELETE', path, noBody);

  Future<T> _send<T>(
    String method,
    String path,
    T Function(dynamic json) parse, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Object? body,
    bool anonymous = false,
    Duration? timeout,
    ResponseType? responseType,
  }) async {
    try {
      final response = await _dio.request<dynamic>(
        path,
        queryParameters: query,
        data: body,
        options: Options(
          method: method,
          headers: headers,
          extra: {anonymousCall: anonymous},
          receiveTimeout: timeout,
          responseType: responseType,
        ),
      );
      return parse(response.data);
    } on DioException catch (e) {
      throw ApiFailure.fromDio(e);
    } on FormatException {
      throw const ApiFailure(FailureKind.unexpected, code: 'response.invalid');
    } on TypeError {
      throw const ApiFailure(FailureKind.unexpected, code: 'response.invalid');
    }
  }
}

/// For answers without a body.
void noBody(dynamic _) {}

/// Builds the client and connects it to [session]. Tests pass their own [adapter].
ApiClient createApiClient(AppConfig config, LocalStore store, SessionManager session, {HttpClientAdapter? adapter}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.usesDemoData ? 'http://demo.invalid/api' : config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ),
  );
  // Long answers are normally read in the background, which tests on demo data cannot wait for.
  if (config.usesDemoData) dio.transformer = SyncTransformer();
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  } else if (config.usesDemoData) {
    dio.httpClientAdapter = DemoBackend();
  }
  dio.interceptors.addAll([ClinicInterceptor(store, config.clinicSlug), RefreshCookieInterceptor(store), AuthInterceptor(session, dio)]);

  final client = ApiClient(dio);
  session.requestRefresh = () => client.post('/auth/refresh', (j) => SessionDto.fromJson(j as Json), anonymous: true);
  session.requestLogout = () => client.post('/auth/logout', noBody, anonymous: true);
  return client;
}
