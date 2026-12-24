import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';
import 'package:nabd_mobile/features/auth/data/auth_repository.dart';
import 'package:nabd_mobile/features/auth/presentation/auth_fields.dart';

import '../support.dart';

void main() {
  late LocalStore store;
  late FakeServer server;
  late SessionManager session;
  late AuthRepository auth;
  var now = DateTime.utc(2026, 12, 24, 10);

  setUp(() async {
    now = DateTime.utc(2026, 12, 24, 10);
    store = await memoryStore();
    session = SessionManager(store, now: () => now);
    server = FakeServer(
      (r) async => switch (r.path) {
        '/auth/register' || '/auth/forgot-password' => reply(200, {'challengeId': 'c1'}),
        '/auth/verify-otp' => reply(200, sessionJson('t1', now.add(const Duration(minutes: 15))), refreshCookie('r1')),
        _ => reply(204),
      },
    );
    final api = createApiClient(const AppConfig(apiBaseUrl: 'http://x/api'), store, session, adapter: server);
    auth = AuthRepository(api, session, store, now: () => now);
  });

  test('sign-up sends what the server expects, then the code with its challenge', () async {
    await auth.register(name: ' Mona ', email: ' a@b.co ', password: 'secret12', dateOfBirth: DateTime(1996, 3, 5), gender: 'female');
    expect(server.requests.single.data, {
      'nameEn': 'Mona',
      'nameAr': 'Mona',
      'email': 'a@b.co',
      'password': 'secret12',
      'dateOfBirth': '1996-03-05',
      'gender': 'female',
    });
    expect('${store.pendingCode('confirmEmail')}', isNot(contains('secret12')));

    await auth.confirmEmail('123456');
    expect(server.requests.last.data, {'challengeId': 'c1', 'code': '123456'});
    expect(session.user.value, isNotNull);
    expect(auth.pending(CodePurpose.confirmEmail), isNull);
  });

  test('a new code waits a minute after each email', () async {
    await auth.requestReset('a@b.co');
    Duration wait() => auth.pending(CodePurpose.resetPassword)!.waitAt(now);
    expect(wait(), const Duration(seconds: 60));
    now = now.add(const Duration(seconds: 45));
    expect(wait(), const Duration(seconds: 15));
    now = now.add(const Duration(seconds: 30));
    expect(wait(), Duration.zero);
    await auth.resend(CodePurpose.resetPassword);
    expect(server.requests.last.data, {'challengeId': 'c1'});
    expect(wait(), const Duration(seconds: 60));
    now = now.subtract(const Duration(days: 1));
    expect(wait(), const Duration(seconds: 60));
  });

  test('a waiting code is forgotten after an hour, or when the clinic changes', () async {
    await auth.requestReset('a@b.co');
    await store.setClinic('giza', const {});
    expect(auth.pending(CodePurpose.resetPassword), isNull);
    await auth.requestReset('a@b.co');
    await store.setClinic('giza', const {});
    expect(auth.pending(CodePurpose.resetPassword), isNotNull);
    now = now.add(const Duration(minutes: 61));
    expect(auth.pending(CodePurpose.resetPassword), isNull);
  });

  test('the code field takes pasted and Arabic digits', () {
    String typed(String text) => CodeFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text)).text;
    expect(typed('123 456'), '123456');
    expect(typed('١٢٣٤٥٦'), '123456');
    expect(typed('code: ۱۲۳۴۵۶۷'), '123456');
  });

  test('checks passwords as the server does', () {
    expect(['abcdefg1', 'كلمةسرية1', 'a1' * 64].every(isStrongPassword), isTrue);
    expect(['abcdef1', 'abcdefgh', '12345678', 'a1' * 65].any(isStrongPassword), isFalse);
  });
}
