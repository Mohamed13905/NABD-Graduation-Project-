import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/contracts/session_dtos.dart';
import 'package:nabd_mobile/core/error/api_failure.dart';
import 'package:nabd_mobile/core/files/picked_file.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/outbox/outbox.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/features/triage/data/triage_repository.dart';
import 'package:nabd_mobile/features/triage/presentation/triage_chat_cubit.dart';

import '../support.dart';

const messageJson = {
  'id': 'm1',
  'clientMessageId': 'x',
  'role': 'patient',
  'kind': 'text',
  'text': 'hello',
  'attachment': null,
  'sentAt': '2027-01-04T09:00:00Z',
};

Map<String, Object?> conversationJson({String status = 'in_progress', bool isEmergency = false}) => {
  'id': 'c1',
  'specialtyKey': 'ent',
  'specialtyNameEn': 'ENT',
  'specialtyNameAr': 'الأنف',
  'language': 'en',
  'status': status,
  'isEmergency': isEmergency,
  'hasAssessment': false,
  'lastActivityAt': '2027-01-04T09:00:00Z',
  'endedAt': null,
  'responseForPatient': null,
  'messages': [
    messageJson,
    {...messageJson, 'id': 'm2', 'clientMessageId': null, 'role': 'assistant', 'kind': 'question'},
  ],
};

final pdf = PickedFile('result.pdf', Uint8List.fromList('%PDF-1.7 test'.codeUnits));

void main() {
  late FakeServer server;
  late SessionManager session;
  late TriageRepository triage;
  late Outbox outbox;

  setUp(() async {
    server = FakeServer((_) async => reply(200, conversationJson()));
    final store = await memoryStore();
    session = SessionManager(store);
    final api = createApiClient(const AppConfig(apiBaseUrl: 'http://test/api'), store, session, adapter: server);
    await session.start(SessionDto.fromJson(sessionJson('t', DateTime.now().add(const Duration(hours: 1)))));
    triage = TriageRepository(api, session);
    outbox = Outbox(store, session, (m) => triage.send(m.place, OutgoingMessage(text: m.text, id: m.id)));
  });
  tearDown(() {
    outbox.dispose();
    triage.dispose();
  });

  test('a conversation starts in one specialty', () async {
    final c = await triage.start('ent', 'ar');
    expect(c.specialtyKey, 'ent');
    expect(server.requests.single.path, '/conversations');
    expect(server.requests.single.data, {'specialtyKey': 'ent', 'language': 'ar'});
  });

  test('a second try keeps the message id and does not upload the file again', () async {
    var tries = 0;
    server.answer = (r) async {
      if (r.path.endsWith('/attachments')) {
        return reply(200, {'id': 'f1', 'fileName': 'result.pdf', 'contentType': 'application/pdf', 'sizeBytes': 13});
      }
      return tries++ == 0 ? reply(500) : reply(200, {'aiAvailable': true, 'conversation': conversationJson()});
    };
    final message = OutgoingMessage(text: '', file: pdf);
    await expectLater(triage.send('c1', message), throwsA(isA<ApiFailure>()));
    await triage.send('c1', message);

    expect(server.paths, ['/conversations/c1/attachments', '/conversations/c1/messages', '/conversations/c1/messages']);
    final bodies = [for (final r in server.requests.skip(1)) r.data];
    expect(bodies[0], bodies[1]);
    expect(bodies[0], {'clientMessageId': message.clientMessageId, 'text': null, 'attachmentId': 'f1'});
    expect(server.requests.last.receiveTimeout, greaterThan(const Duration(seconds: 60)));
  });

  test('an emergency is announced once, and an old one is not announced', () async {
    server.answer = (_) async => reply(200, conversationJson(status: 'pending_doctor_review', isEmergency: true));
    await triage.get('c1');
    expect(triage.emergency.value, isNull);

    server.answer = (_) async => reply(200, conversationJson());
    await triage.get('c1');
    server.answer = (_) async =>
        reply(200, {'aiAvailable': true, 'conversation': conversationJson(status: 'pending_doctor_review', isEmergency: true)});
    await triage.send('c1', OutgoingMessage(text: 'x'));
    expect(triage.emergency.value?.id, 'c1');

    triage.emergencyShown();
    await triage.send('c1', OutgoingMessage(text: 'x'));
    expect(triage.emergency.value, isNull);
  });

  test('an answer after signing out announces nothing', () async {
    await triage.get('c1');
    server.answer = (r) async {
      if (r.path == '/auth/logout') return reply(204);
      await session.signOut();
      return reply(200, {'aiAvailable': true, 'conversation': conversationJson(status: 'pending_doctor_review', isEmergency: true)});
    };
    await triage.send('c1', OutgoingMessage(text: 'x'));
    expect(triage.emergency.value, isNull);
  });

  group('chat', () {
    late TriageChatCubit chat;
    var cleared = 0;

    setUp(() async {
      cleared = 0;
      chat = TriageChatCubit(triage, outbox, 'c1', clearDraft: () => cleared++);
      await chat.stream.first;
    });
    tearDown(() => chat.close());

    test('no AI answer keeps the message for another try, and the draft goes', () async {
      server.answer = (_) async => reply(200, {'aiAvailable': false, 'conversation': conversationJson()});
      expect(chat.send('hello'), isTrue);
      await chat.stream.firstWhere((s) => s.step == OutgoingStep.unanswered);
      expect(cleared, 1);
      final first = (server.requests.last.data as Map)['clientMessageId'];
      server.answer = (_) async => reply(200, {'aiAvailable': true, 'conversation': conversationJson()});
      await chat.retry();
      expect((server.requests.last.data as Map)['clientMessageId'], first);
      expect(chat.state.step, OutgoingStep.none);
    });

    test('a refused message keeps the draft and blocks a second message', () async {
      server.answer = (_) async => reply(400);
      chat.send('hello');
      await chat.stream.firstWhere((s) => s.step == OutgoingStep.failed);
      expect((cleared, chat.send('another'), chat.state.canEnd), (0, false, false));
    });

    test('a message the server could not take waits, and is sent later with the same id', () async {
      server.answer = (_) async => reply(503);
      chat.send('hello');
      await chat.stream.firstWhere((s) => s.step == OutgoingStep.waiting);
      expect((chat.send('another'), outbox.messages.single.text), (false, 'hello'));
      final first = (server.requests.last.data as Map)['clientMessageId'];

      server.answer = (r) async =>
          r.method == 'POST' ? reply(200, {'aiAvailable': true, 'conversation': conversationJson()}) : reply(200, conversationJson());
      await outbox.flush();
      final sent = server.requests.lastWhere((r) => r.method == 'POST');
      expect((sent.data as Map)['clientMessageId'], first);
      expect((chat.state.step, outbox.messages.length), (OutgoingStep.none, 0));
    });

    test('a waiting message that the server refuses comes back for the patient to decide', () async {
      server.answer = (_) async => reply(503);
      chat.send('hello');
      await chat.stream.firstWhere((s) => s.step == OutgoingStep.waiting);
      server.answer = (r) async => r.method == 'POST' ? reply(400, {'code': 'message.text'}) : reply(200, conversationJson());
      await outbox.flush();
      expect((chat.state.step, chat.state.outgoing?.text, outbox.messages.length), (OutgoingStep.failed, 'hello', 0));
    });

    test('a waiting message can be deleted', () async {
      server.answer = (_) async => reply(503);
      chat.send('hello');
      await chat.stream.firstWhere((s) => s.step == OutgoingStep.waiting);
      await chat.discard();
      expect((chat.state.step, chat.state.canWrite, outbox.messages.length), (OutgoingStep.none, true, 0));
    });

    test('a file is not kept on the phone, so it does not wait', () async {
      server.answer = (_) async => reply(503);
      chat.send('look', pdf);
      await chat.stream.firstWhere((s) => s.step == OutgoingStep.failed);
      expect(outbox.messages, isEmpty);
    });

    test('a saved message without an answer can be sent again after opening the chat', () async {
      server.answer = (_) async => reply(200, {
        ...conversationJson(),
        'messages': [messageJson],
      });
      await chat.load();
      expect((chat.state.step, chat.state.outgoing?.clientMessageId, chat.state.showsOutgoing), (OutgoingStep.unanswered, 'x', false));
    });

    test('a chat that ended elsewhere shows its new state', () async {
      server.answer = (r) async =>
          r.method == 'POST' ? reply(409, {'code': 'conversation.ended'}) : reply(200, conversationJson(status: 'pending_doctor_review'));
      chat.send('hello');
      final state = await chat.stream.firstWhere((s) => s.conversation!.status == ConversationStatus.pendingDoctorReview);
      expect(state.isOpen, isFalse);
    });
  });

  test('files are checked by content and size, as on the server', () {
    expect(pdf.contentType, 'application/pdf');
    PickedFile make(List<int> bytes) => PickedFile('a.pdf', Uint8List.fromList(bytes));
    Matcher refused(String code) => throwsA(isA<ApiFailure>().having((e) => e.code, 'code', code));
    expect(() => make('MZ not a pdf'.codeUnits), refused('file.type'));
    expect(() => make([]), refused('file.type'));
    expect(() => make([...'%PDF-'.codeUnits, ...List.filled(PickedFile.maxBytes, 0)]), refused('file.size'));
    expect('${pdf.toForm().files.single.value.contentType}', 'application/pdf');
  });
}
