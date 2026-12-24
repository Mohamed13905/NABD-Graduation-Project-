import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/clinic_dtos.dart';
import 'package:nabd_mobile/core/contracts/json.dart';
import 'package:nabd_mobile/core/contracts/session_dtos.dart';
import 'package:nabd_mobile/core/error/api_failure.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';

import '../support.dart';

void main() {
  late LocalStore store;
  late SessionManager session;
  late FakeServer server;
  late ApiClient api;
  late DateTime now;

  Future<void> signIn({Duration lasts = const Duration(minutes: 15)}) async {
    await store.setRefreshToken('r1');
    await session.start(SessionDto.fromJson(sessionJson('t1', now.add(lasts))));
  }

  Matcher failure(FailureKind kind) => throwsA(isA<ApiFailure>().having((f) => f.kind, 'kind', kind));

  setUp(() async {
    now = DateTime.utc(2026, 12, 24, 10);
    store = await memoryStore();
    session = SessionManager(store, now: () => now);
    server = FakeServer((_) async => reply(200, <String, dynamic>{}));
    api = createApiClient(
      const AppConfig(apiBaseUrl: 'http://10.0.2.2:5251/api', clinicSlug: 'nabd'),
      store,
      session,
      adapter: server,
    );
  });

  test('sends the clinic and token, and the refresh cookie only to /auth', () async {
    await signIn();
    await api.get('/me', noBody);
    await api.post('/auth/login-code', noBody, body: {'email': 'a@b.c'}, anonymous: true);

    expect('${server.requests[0].uri}', 'http://10.0.2.2:5251/api/me');
    expect(server.sentHeaders[0], containsPair('X-NABD-Clinic', 'nabd'));
    expect(server.sentHeaders[0], containsPair('Authorization', 'Bearer t1'));
    expect(server.sentHeaders[0], isNot(contains('Cookie')));
    expect(server.sentHeaders[1], containsPair('Cookie', 'nabd_refresh=r1'));
    expect(server.sentHeaders[1], isNot(contains('Authorization')));
  });

  test('the clinic a visitor chose wins over the default', () async {
    await store.setClinic('giza', const {});
    await api.get('/clinic', noBody);
    await api.get('/clinic', noBody, headers: {'X-NABD-Clinic': 'other'});
    await api.get('/clinic', noBody, headers: {'X-NABD-Clinic': ''});
    expect(server.sentHeaders.map((h) => h['X-NABD-Clinic']), ['giza', 'other', null]);
  });

  test('keeps the refresh cookie from a sign-in answer', () async {
    server.answer = (_) async => reply(200, sessionJson('t1', now.add(const Duration(minutes: 15))), refreshCookie('r9'));
    await session.start(await api.post('/auth/login', (j) => SessionDto.fromJson(j as Json), anonymous: true));
    expect(store.refreshToken, 'r9');
    expect(session.user.value!.name.of('ar'), 'منى عادل');
  });

  test('renews an expiring token before the request', () async {
    await signIn(lasts: const Duration(seconds: 30));
    server.answer = (r) async => r.path == '/auth/refresh'
        ? reply(200, sessionJson('t2', now.add(const Duration(minutes: 15))), refreshCookie('r2'))
        : reply(200, <String, dynamic>{});
    await api.get('/me', noBody);
    expect(server.paths, ['/auth/refresh', '/me']);
    expect(server.sentHeaders[1]['Authorization'], 'Bearer t2');
    expect(store.refreshToken, 'r2');
  });

  test('several 401 answers share one refresh, and each request is sent again', () async {
    await signIn();
    server.answer = (r) async {
      if (r.path == '/auth/refresh') {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return reply(200, sessionJson('t2', now.add(const Duration(minutes: 15))), refreshCookie('r2'));
      }
      return r.headers['Authorization'] == 'Bearer t2' ? reply(200, {'ok': r.path}) : reply(401);
    };
    final results = await Future.wait([
      for (final p in ['/a', '/b', '/c']) api.get(p, (j) => (j as Json)['ok']),
    ]);
    expect(results, ['/a', '/b', '/c']);
    expect(server.paths.where((p) => p == '/auth/refresh'), hasLength(1));
  });

  test('a file upload can be sent again after a 401', () async {
    await signIn();
    server.answer = (r) async => switch (r.path) {
      '/auth/refresh' => reply(200, sessionJson('t2', now.add(const Duration(minutes: 15))), refreshCookie('r2')),
      _ => r.headers['Authorization'] == 'Bearer t2' ? reply(200, {'id': 'f1'}) : reply(401),
    };
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes([1, 2, 3], filename: 'a.png'),
    });
    expect(await api.post('/documents', (j) => (j as Json)['id'], body: form), 'f1');
  });

  test('a second 401 is not retried for ever', () async {
    await signIn();
    server.answer = (r) async =>
        r.path == '/auth/refresh' ? reply(200, sessionJson('t2', now.add(const Duration(minutes: 15))), refreshCookie('r2')) : reply(401);
    await expectLater(api.get('/me', noBody), failure(FailureKind.unauthorized));
    expect(server.paths, ['/me', '/auth/refresh', '/me']);
  });

  for (final (name, answer) in [
    ('an expired refresh token', () => reply(401, {'code': 'token.invalid'}, deletedCookie)),
    ('a refresh token that was already replaced', () => reply(409, {'code': 'token.already_rotated'})),
  ]) {
    test('$name ends the session and keeps drafts', () async {
      await signIn();
      await store.setDraft('u', 'ent', 'my ear hurts');
      server.answer = (r) async => r.path == '/auth/refresh' ? answer() : reply(401);
      await expectLater(api.get('/me', noBody), failure(FailureKind.unauthorized));
      expect(session.user.value, isNull);
      expect(store.refreshToken, isNull);
      expect(store.draft('u', 'ent'), 'my ear hurts');
    });
  }

  test('a lost connection during refresh does not sign the user out', () async {
    await signIn(lasts: const Duration(minutes: -1));
    server.answer = (_) async => throw const SocketException('down');
    await expectLater(api.get('/me', noBody), failure(FailureKind.offline));
    expect(store.refreshToken, 'r1');
    expect(session.user.value, isNotNull);
  });

  test('the user is still known after a restart', () async {
    await signIn();
    expect(SessionManager(store).user.value!.email, 'patient@nabd.test');
  });

  test('signing out offline still clears everything', () async {
    await signIn();
    await store.setDraft('u', 'ent', 'my ear hurts');
    server.answer = (_) async => throw const SocketException('down');
    await session.signOut();
    expect(session.user.value, isNull);
    expect([store.refreshToken, store.user, store.draft('u', 'ent')], everyElement(isNull));
    server.answer = (_) async => reply(200, <String, dynamic>{});
    await api.get('/clinic', noBody);
    expect(server.sentHeaders.last, isNot(contains('Authorization')));
  });

  test('reads ProblemDetails', () async {
    server.answer = (_) async => reply(400, {
      'status': 400,
      'detail': 'Check the highlighted fields.',
      'code': 'validation',
      'errors': {
        'email': ['Not an email.'],
      },
    });
    final e = await api.get('/x', noBody).then<ApiFailure?>((_) => null, onError: (Object e) => e as ApiFailure);
    expect((e!.kind, e.code), (FailureKind.validation, 'validation'));
    expect(e.fieldErrors['email'], ['Not an email.']);

    server.answer = (_) async => reply(
      429,
      {'code': 'rate_limit'},
      {
        'retry-after': ['60'],
      },
    );
    final limited = await api.get('/x', noBody).then<ApiFailure?>((_) => null, onError: (Object e) => e as ApiFailure);
    expect((limited!.kind, limited.retryAfter), (FailureKind.rateLimited, const Duration(minutes: 1)));
  });

  test('an answer that breaks the contract is an error, not a crash', () async {
    server.answer = (_) async => reply(200, {'slug': 'nabd'});
    await expectLater(api.get('/clinic', (j) => ClinicDto.fromJson(j as Json)), failure(FailureKind.unexpected));
  });

  test('demo data goes through the same client', () async {
    final demoSession = SessionManager(store);
    final demo = createApiClient(const AppConfig(), store, demoSession);
    expect((await demo.get('/clinic', (j) => ClinicDto.fromJson(j as Json))).timeZoneId, 'Africa/Cairo');
    expect(await demo.get('/specialties', (j) => parseList(j, SpecialtyDto.fromJson)), hasLength(5));
    await expectLater(demo.get('/doctors', (j) => parseList(j, DoctorDto.fromJson)), completion(hasLength(5)));
  });
}
