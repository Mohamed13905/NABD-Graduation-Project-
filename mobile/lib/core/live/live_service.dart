import 'dart:async';

import '../contracts/enums.dart';
import '../contracts/json.dart';
import '../session/session_manager.dart';

/// The server's hubs the app listens to, with their events.
enum LiveHub {
  conversations(['ConversationStatusChanged', 'ReviewCreated', 'ReviewUpdated', 'EmergencyRaised', 'EmergencyAcknowledged']),
  notifications(['NotificationCreated', 'AppointmentUpdated', 'PaymentUpdated']),
  chat(['MessageCreated', 'MessageDelivered', 'MessagesRead']),
  queue(['QueueUpdated']);

  const LiveHub(this.events);

  final List<String> events;
}

/// Something changed on the server. It carries ids only, so read the data through the API.
class LiveEvent {
  const LiveEvent(this.hub, this.name, [this.data = const {}]);

  /// The hub has just connected, and anything may have changed before that.
  const LiveEvent.connected(this.hub) : name = '', data = const {};

  final LiveHub hub;
  final String name;
  final Json data;

  bool get isConnected => name.isEmpty;
}

/// One connection to one hub. It is used once.
abstract interface class LiveConnection {
  /// Throws when it cannot connect. [onClosed] follows when a working connection ends.
  Future<void> start({required void Function(String name, Json data) onEvent, required void Function() onClosed});

  Future<void> stop();
}

/// Keeps the hubs connected while a patient or doctor is signed in and the app is on screen.
/// The server closes each connection when its token expires, so this always connects again, with a new token.
class LiveService {
  LiveService(this._session, this._open, {this.waits = const [2, 5, 10, 30]});

  final SessionManager _session;
  final LiveConnection Function(LiveHub hub) _open;

  /// Seconds before each new try. The last one repeats.
  final List<num> waits;

  final _events = StreamController<LiveEvent>.broadcast();
  final _connections = <LiveConnection>{};
  final _timers = <Timer>{};
  String? _userId;
  bool _isForeground = true;

  /// Changes with the user or the foreground, so an old connection can tell that it is over.
  int _run = 0;

  Stream<LiveEvent> get events => _events.stream;

  void start() {
    _session.user.addListener(_update);
    _update();
  }

  /// Phones cut connections in the background, so the app closes them itself.
  set isForeground(bool value) {
    if (value == _isForeground) return;
    _isForeground = value;
    _update();
  }

  void dispose() {
    _session.user.removeListener(_update);
    _stop();
    _events.close();
  }

  void _update() {
    final user = _session.user.value;
    final listens = _isForeground && (user?.role == UserRole.patient || user?.role == UserRole.doctor);
    final id = listens ? user!.id : null;
    // The user object is also replaced each time the token is renewed.
    if (id == _userId && _run > 0) return;
    _stop();
    _userId = id;
    if (id != null) {
      for (final hub in LiveHub.values) {
        _keepConnected(hub, _run);
      }
    }
  }

  void _stop() {
    _run++;
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    for (final connection in _connections.toList()) {
      _close(connection);
    }
  }

  Future<void> _keepConnected(LiveHub hub, int run) async {
    var failures = 0;
    while (run == _run) {
      final closed = Completer<void>();
      final connection = _open(hub);
      _connections.add(connection);
      try {
        await connection.start(
          onEvent: (name, data) {
            if (run == _run) _events.add(LiveEvent(hub, name, data));
          },
          onClosed: () {
            if (!closed.isCompleted) closed.complete();
          },
        );
        if (run == _run) {
          failures = 0;
          _events.add(LiveEvent.connected(hub));
          await closed.future;
        }
      } on Object {
        // Offline, or the server is away.
        failures++;
      }
      _close(connection);
      if (run != _run) return;
      await _wait(waits[failures.clamp(0, waits.length - 1)]);
    }
  }

  void _close(LiveConnection connection) {
    if (_connections.remove(connection)) connection.stop().ignore();
  }

  Future<void> _wait(num seconds) {
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(Duration(milliseconds: (seconds * 1000).round()), () {
      _timers.remove(timer);
      done.complete();
    });
    _timers.add(timer);
    return done.future;
  }
}
