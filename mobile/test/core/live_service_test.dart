import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/contracts/json.dart';
import 'package:nabd_mobile/core/contracts/session_dtos.dart';
import 'package:nabd_mobile/core/live/live_service.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';

import '../support.dart';

class FakeConnection implements LiveConnection {
  FakeConnection(this.hub, {this.fails = false});

  final LiveHub hub;
  final bool fails;
  late void Function(String, Json) send;
  late void Function() close;
  bool isStopped = false;

  @override
  Future<void> start({required void Function(String name, Json data) onEvent, required void Function() onClosed}) async {
    if (fails) throw Exception('offline');
    send = onEvent;
    close = onClosed;
  }

  @override
  Future<void> stop() async => isStopped = true;
}

void main() {
  late SessionManager session;
  late LiveService live;
  final opened = <FakeConnection>[];
  final events = <String>[];
  var failing = 0;

  Future<void> pause([int ms = 5]) => Future<void>.delayed(Duration(milliseconds: ms));
  Future<void> signIn([Json user = userJson]) =>
      session.start(SessionDto.fromJson({...sessionJson('t', DateTime.now().add(const Duration(minutes: 15))), 'user': user}));
  Iterable<FakeConnection> chats() => opened.where((c) => c.hub == LiveHub.chat);

  setUp(() async {
    opened.clear();
    events.clear();
    failing = 0;
    session = SessionManager(await memoryStore())
      ..requestRefresh = (() => throw UnimplementedError())
      ..requestLogout = () async {};
    live = LiveService(session, (hub) {
      final connection = FakeConnection(hub, fails: hub == LiveHub.chat && failing-- > 0);
      opened.add(connection);
      return connection;
    }, waits: [0.01, 0.01]);
    live.events.where((e) => e.hub == LiveHub.chat).listen((e) => events.add(e.isConnected ? 'connected' : e.name));
    live.start();
  });
  tearDown(() => live.dispose());

  test('it connects on sign-in and stops on sign-out', () async {
    expect(opened, isEmpty);
    await signIn();
    await pause();
    expect(opened.map((c) => c.hub), LiveHub.values);
    chats().single.send('MessageCreated', {});
    await pause();
    expect(events, ['connected', 'MessageCreated']);

    await session.signOut();
    expect(opened.every((c) => c.isStopped), isTrue);
    chats().single.send('MessageCreated', {});
    await pause(40);
    expect(events, hasLength(2), reason: 'the next user must not hear the last one’s events');
    expect(opened, hasLength(LiveHub.values.length));
  });

  test('a renewed token keeps the connection, and a closed one opens again', () async {
    await signIn();
    await pause();
    await signIn();
    await pause();
    expect(chats(), hasLength(1));

    // The server does this when the token expires.
    chats().single.close();
    await pause(40);
    expect(chats(), hasLength(2));
    expect(events, ['connected', 'connected'], reason: 'so screens read what they missed');
  });

  test('it keeps trying while the server is away', () async {
    failing = 3;
    await signIn();
    await pause(150);
    expect(chats(), hasLength(4));
    expect(events, ['connected']);
  });

  test('it disconnects in the background, and admins get no connection', () async {
    await signIn();
    await pause();
    live.isForeground = false;
    expect(opened.every((c) => c.isStopped), isTrue);
    await pause(40);
    expect(opened, hasLength(LiveHub.values.length));
    live.isForeground = true;
    await pause();
    expect(opened, hasLength(LiveHub.values.length * 2));

    await session.signOut();
    await signIn({...userJson, 'role': 'admin', 'patientId': null});
    await pause();
    expect(opened, hasLength(LiveHub.values.length * 2));
  });
}
