import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/contracts/message_dtos.dart';
import 'package:nabd_mobile/core/contracts/session_dtos.dart';
import 'package:nabd_mobile/core/live/live_service.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/outbox/outbox.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/features/messages/data/message_repository.dart';
import 'package:nabd_mobile/features/messages/presentation/thread_cubit.dart';

import '../support.dart';

const doctorId = 'd1';

Map<String, Object?> messageJson(int n, {bool isFromDoctor = false, String status = 'sent', String? text}) => {
  'id': 'm$n',
  'patientId': userJson['patientId'],
  'doctorId': doctorId,
  'isFromDoctor': isFromDoctor,
  'text': text ?? 'text $n',
  'attachment': null,
  'sentAt': '2026-12-24T10:0$n:00Z',
  'deliveredAt': null,
  'readAt': null,
  'status': status,
};

void main() {
  late FakeServer server;
  late StreamController<LiveEvent> live;
  late MessageRepository repository;
  late Outbox outbox;
  late List<Map<String, Object?>> stored;
  late Future<ResponseBody> Function(RequestOptions r) onSend;
  var draftsCleared = 0;

  Future<void> pause() => Future<void>.delayed(const Duration(milliseconds: 100));
  Iterable<RequestOptions> sent(String path) => server.requests.where((r) => r.method == 'POST' && r.path == path);
  void receipt(String name, List<String> ids, String field) => live.add(
    LiveEvent(LiveHub.chat, name, {
      'patientId': userJson['patientId'],
      'doctorId': doctorId,
      'messageIds': ids,
      field: '2026-12-24T11:00:00Z',
    }),
  );

  setUp(() async {
    draftsCleared = 0;
    stored = [messageJson(1), messageJson(2, isFromDoctor: true)];
    onSend = (r) async {
      final message = messageJson(stored.length + 1, text: (r.data as Map)['text'] as String?);
      stored.add(message);
      return reply(200, message);
    };
    server = FakeServer((r) async {
      if (r.path == '/messages' && r.method == 'GET') return reply(200, stored);
      if (r.path == '/messages') return onSend(r);
      return reply(204);
    });
    final store = await memoryStore();
    final session = SessionManager(store);
    final api = createApiClient(const AppConfig(apiBaseUrl: 'http://test/api'), store, session, adapter: server);
    await session.start(SessionDto.fromJson(sessionJson('t', DateTime.now().add(const Duration(minutes: 15)))));
    live = StreamController.broadcast();
    repository = MessageRepository(api, session, live.stream);
    outbox = Outbox(store, session, repository.sendWaiting);
  });
  tearDown(() {
    outbox.dispose();
    repository.dispose();
    live.close();
  });

  Future<ThreadCubit> open() async {
    final cubit = ThreadCubit(repository, outbox, doctorId, clearDraft: () => draftsCleared++);
    addTearDown(cubit.close);
    if (cubit.state.messages == null) await cubit.stream.firstWhere((s) => s.messages != null);
    await pause();
    return cubit;
  }

  test('receipts apply at once and never go back', () async {
    final cubit = await open();
    final loads = server.requests.length;
    MessageStatus status() => cubit.state.messages!.first.status;
    expect(status(), MessageStatus.sent);
    receipt('MessageDelivered', ['m1'], 'deliveredAt');
    await pause();
    expect(status(), MessageStatus.delivered);
    receipt('MessagesRead', ['m1'], 'readAt');
    receipt('MessageDelivered', ['m1'], 'deliveredAt');
    await pause();
    expect(status(), MessageStatus.read);
    expect(cubit.state.messages!.first.readAt, DateTime.utc(2026, 12, 24, 11));
    expect(server.requests, hasLength(loads), reason: 'a receipt needs no new read');
  });

  test('what arrives is marked delivered, and read only when asked', () async {
    final cubit = await open();
    live.add(const LiveEvent.connected(LiveHub.chat));
    await pause();
    expect(sent('/chat/messages/delivered').single.data, {'messageIds': null});

    stored.add(messageJson(3, isFromDoctor: true));
    final created = {'patientId': userJson['patientId'], 'doctorId': doctorId, 'messageId': 'm3', 'isFromDoctor': true};
    live.add(LiveEvent(LiveHub.chat, 'MessageCreated', created));
    await pause();
    expect(cubit.state.messages, hasLength(3));
    expect(sent('/chat/messages/delivered').last.data, {
      'messageIds': ['m3'],
    });
    expect(sent('/chat/messages/read'), isEmpty);

    await cubit.markRead();
    expect(sent('/chat/messages/read').single.data, {'lastReadMessageId': 'm3'});
    expect(cubit.state.messages!.map((m) => m.status), [MessageStatus.sent, MessageStatus.read, MessageStatus.read]);
    await cubit.markRead();
    expect(sent('/chat/messages/read'), hasLength(1));
  });

  test('another conversation’s events change nothing here', () async {
    await open();
    final loads = server.requests.length;
    live.add(
      const LiveEvent(LiveHub.chat, 'MessageCreated', {'doctorId': 'd2', 'patientId': 'p', 'messageId': 'x', 'isFromDoctor': false}),
    );
    await pause();
    expect(server.requests, hasLength(loads));
  });

  test('a message is shown once, even when its live event comes before the answer', () async {
    final cubit = await open();
    final answer = Completer<ResponseBody>();
    onSend = (r) {
      stored.add(messageJson(3, text: 'Hello'));
      live.add(
        LiveEvent(LiveHub.chat, 'MessageCreated', {
          'patientId': userJson['patientId'],
          'doctorId': doctorId,
          'messageId': 'm3',
          'isFromDoctor': false,
        }),
      );
      return answer.future;
    };
    expect(cubit.send(' Hello '), isTrue);
    expect(cubit.send('second'), isFalse, reason: 'one at a time');
    await pause();
    expect(cubit.state.isSending, isTrue);
    expect(cubit.state.messages, hasLength(2));
    answer.complete(reply(200, stored.last));
    await pause();
    expect(cubit.state.outgoing, isNull);
    expect(cubit.state.messages!.map((m) => m.id), ['m1', 'm2', 'm3']);
    expect(draftsCleared, 1);
  });

  test('trying again does not send a message that had arrived', () async {
    final cubit = await open();
    onSend = (r) async {
      stored.add(messageJson(3, text: 'Hello'));
      return reply(504);
    };
    cubit.send('Hello');
    await pause();
    expect(cubit.state.isWaiting, isTrue);
    expect(draftsCleared, 0);
    // It is on the server and in the outbox, and still shown once.
    await cubit.load();
    expect((cubit.state.messages!.length, cubit.state.outgoing?.text), (2, 'Hello'));
    await cubit.retry();
    await pause();
    expect(cubit.state.outgoing, isNull);
    expect(cubit.state.messages, hasLength(3));
    expect(sent('/messages'), hasLength(1));
    expect(outbox.messages, isEmpty);
  });

  test('trying again sends a message that was lost', () async {
    final cubit = await open();
    final works = onSend;
    onSend = (_) async => reply(503);
    // The same words as an older message must not look like this one.
    cubit.send('text 1');
    await pause();
    onSend = works;
    await cubit.retry();
    await pause();
    expect(sent('/messages'), hasLength(2));
    expect(cubit.state.messages, hasLength(3));
    expect(cubit.state.outgoing, isNull);
  });

  test('a message without a receipt time is unchanged', () {
    final message = DirectMessageDto.fromJson(messageJson(1));
    expect(message.withReceipt(), same(message));
  });
}
