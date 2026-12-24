import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/contracts/session_dtos.dart';
import 'package:nabd_mobile/core/error/api_failure.dart';
import 'package:nabd_mobile/core/outbox/outbox.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';

import '../support.dart';

WaitingMessage message(int n) => WaitingMessage(id: 'id$n', kind: OutboxKind.triage, place: 'c$n', text: 'text $n');

void main() {
  late LocalStore store;
  late SessionManager session;
  late List<String> sent;
  late Future<void> Function(WaitingMessage m) send;
  late Outbox outbox;
  final userId = userJson['id']! as String;

  Outbox open() => Outbox(store, session, (m) => send(m));

  setUp(() async {
    store = await memoryStore();
    session = SessionManager(store)..requestLogout = () async {};
    await session.start(SessionDto.fromJson(sessionJson('t', DateTime.now().add(const Duration(hours: 1)))));
    sent = [];
    send = (m) async => sent.add(m.id);
    outbox = open();
  });
  tearDown(() => outbox.dispose());

  test('messages survive a restart, and go out in order', () async {
    await outbox.add(message(1));
    await outbox.add(message(2));
    outbox.dispose();
    outbox = open();
    expect(outbox.messages.map((m) => m.text), ['text 1', 'text 2']);
    await outbox.flush();
    expect(sent, ['id1', 'id2']);
    expect(outbox.messages, isEmpty);
  });

  test('still offline, everything stays and the rest is not tried', () async {
    await outbox.add(message(1));
    await outbox.add(message(2));
    var tries = 0;
    send = (_) async {
      tries++;
      throw const ApiFailure(FailureKind.offline);
    };
    await outbox.flush();
    expect((tries, outbox.messages.length), (1, 2));
  });

  test('a refused text becomes a draft again, and the next one still goes out', () async {
    await outbox.add(message(1));
    await outbox.add(message(2));
    send = (m) async => m.id == 'id1' ? throw const ApiFailure(FailureKind.conflict, code: 'conversation.ended') : sent.add(m.id);
    await outbox.flush();
    expect(sent, ['id2']);
    expect((outbox.messages.isEmpty, store.draft(userId, 'c1')), (true, 'text 1'));
    expect(outbox.takeRefusal('c1')?.code, 'conversation.ended');
    expect(outbox.takeRefusal('c1'), isNull);
  });

  test('two calls at once send each message once', () async {
    await outbox.add(message(1));
    send = (m) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      sent.add(m.id);
    };
    await Future.wait([outbox.flush(), outbox.flush()]);
    expect(sent, ['id1']);
  });

  test('a message on its way cannot be deleted', () async {
    await outbox.add(message(1));
    send = (m) async {
      await outbox.remove(m);
      expect(outbox.messages, hasLength(1));
    };
    await outbox.flush();
    expect(outbox.messages, isEmpty);
  });

  test('signing out removes them, and stops the ones that follow', () async {
    await outbox.add(message(1));
    await outbox.add(message(2));
    send = (m) async {
      sent.add(m.id);
      await session.signOut();
      throw const ApiFailure(FailureKind.conflict);
    };
    await outbox.flush();
    expect(sent, ['id1']);
    expect((store.outbox(userId).length, store.draft(userId, 'c1')), (0, null));
  });

  test('when the session ends by itself they wait for the same user', () async {
    await outbox.add(message(1));
    await store.clearSession();
    expect(store.outbox(userId), hasLength(1));
    expect(store.outbox('someone else'), isEmpty);
  });
}
