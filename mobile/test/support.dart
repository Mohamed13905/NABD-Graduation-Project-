import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';

int _boxes = 0;

/// A store that lives in memory only.
Future<LocalStore> memoryStore() async {
  final n = _boxes++;
  return LocalStore(
    await Hive.openBox<String>('settings$n', bytes: Uint8List(0)),
    await Hive.openBox<String>('private$n', bytes: Uint8List(0)),
  );
}

/// Answers requests from a function and remembers them.
class FakeServer implements HttpClientAdapter {
  FakeServer(this.answer);

  Future<ResponseBody> Function(RequestOptions request) answer;
  final requests = <RequestOptions>[];
  final sentHeaders = <Map<String, dynamic>>[];

  Iterable<String> get paths => requests.map((r) => r.path);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    // Read the body, as a real connection does.
    await requestStream?.drain<void>();
    requests.add(options);
    sentHeaders.add({...options.headers});
    return answer(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody reply(int status, [Object? body, Map<String, List<String>> headers = const {}]) => ResponseBody.fromString(
  body == null ? '' : jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [status >= 400 ? 'application/problem+json' : 'application/json; charset=utf-8'],
    ...headers,
  },
);

Map<String, List<String>> refreshCookie(String value) => {
  'set-cookie': ['nabd_refresh=$value; expires=Thu, 07 Jan 2027 10:00:00 GMT; path=/api/auth; secure; samesite=strict; httponly'],
};

/// The cookie ASP.NET Core sends to delete it.
const deletedCookie = {
  'set-cookie': ['nabd_refresh=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/api/auth; secure; samesite=strict; httponly'],
};

const userJson = {
  'id': '019b4f00-0000-7000-8000-000000000001',
  'nameEn': 'Mona Adel',
  'nameAr': 'منى عادل',
  'email': 'patient@nabd.test',
  'role': 'patient',
  'patientId': '019b4f00-0000-7000-8000-000000000002',
  'doctorId': null,
  'specialtyKeys': <String>[],
  'canUsePhysicalTherapy': false,
};

Map<String, dynamic> sessionJson(String token, DateTime expiresAt) => {
  'accessToken': token,
  'expiresAt': expiresAt.toUtc().toIso8601String(),
  'user': userJson,
};
