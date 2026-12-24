import 'dart:async';

import 'package:flutter/foundation.dart';

import '../contracts/json.dart';
import '../error/api_failure.dart';
import '../session/session_manager.dart';
import '../storage/local_store.dart';

enum OutboxKind { triage, direct }

/// A text the user sent while the server could not be reached.
class WaitingMessage {
  const WaitingMessage({required this.id, required this.kind, required this.place, required this.text, this.after});

  WaitingMessage.fromJson(Json j)
    : id = j.read('id'),
      kind = OutboxKind.values.byName(j.read('kind')),
      place = j.read('place'),
      text = j.read('text'),
      after = j.read('after');

  /// Stays the same for each try. In an AI chat it is the clientMessageId.
  final String id;
  final OutboxKind kind;

  /// The conversation, doctor or patient it is for, as in the draft's name.
  final String place;
  final String text;

  /// The newest message that was there before, to recognise one that did arrive.
  final String? after;

  Json toJson() => {'id': id, 'kind': kind.name, 'place': place, 'text': text, 'after': after};
}

/// Sends waiting messages once the server can be reached again, even after the app was closed in between.
///
/// Only texts the user has sent themselves come here. A doctor's decision never does: it needs the newest
/// state of the review, so it stays a draft until the doctor sends it. Files are not kept on the phone either.
class Outbox {
  Outbox(this._store, this._session, this._send);

  static const _wait = Duration(seconds: 30);

  final LocalStore _store;
  final SessionManager _session;
  final Future<void> Function(WaitingMessage message) _send;

  final _changes = ValueNotifier(0);
  final _refusals = <String, ApiFailure>{};
  String? _sendingId;
  Timer? _timer;
  bool _isRunning = false;
  bool _isDisposed = false;

  /// Whether trying later can help.
  static bool canWait(ApiFailure e) =>
      const {FailureKind.offline, FailureKind.timeout, FailureKind.unavailable, FailureKind.rateLimited}.contains(e.kind);

  /// Changes whenever a message was added, sent, deleted or refused.
  Listenable get changes => _changes;

  String? get _userId => _session.user.value?.id;

  List<WaitingMessage> get messages => switch (_userId) {
    final id? => [for (final j in _store.outbox(id)) WaitingMessage.fromJson(j)],
    _ => const [],
  };

  /// There is at most one for each place, because the next one cannot be written before it is sent or deleted.
  WaitingMessage? at(String place) => messages.where((m) => m.place == place).firstOrNull;

  bool isSending(WaitingMessage message) => message.id == _sendingId;

  /// Why the server refused the last message for this place. Reading it clears it.
  ApiFailure? takeRefusal(String place) => _refusals.remove(place);

  Future<void> add(WaitingMessage message) async {
    final userId = _userId;
    if (userId == null) return;
    await _store.setOutbox(userId, [
      for (final m in messages)
        if (m.place != message.place) m.toJson(),
      message.toJson(),
    ]);
    _changed();
    _tryLater();
  }

  /// Deletes a message that is not being sent right now.
  Future<void> remove(WaitingMessage message) async {
    if (isSending(message)) return;
    await _drop(_userId, message);
    _changed();
  }

  /// Sends everything that waits. Call it when the connection may be back.
  Future<void> flush() async {
    if (_isRunning || _isDisposed) return;
    _isRunning = true;
    _timer?.cancel();
    try {
      final userId = _userId;
      for (final message in messages) {
        // Deleted, or signed out, while another one was being sent.
        if (_userId != userId || !messages.any((m) => m.id == message.id)) continue;
        _sendingId = message.id;
        _changed();
        try {
          await _send(message);
          await _drop(userId, message);
          await _store.setDraft(userId!, message.place, '');
        } on ApiFailure catch (e) {
          if (_userId != userId) return;
          if (canWait(e) || e.kind == FailureKind.unauthorized) {
            _tryLater();
            return;
          }
          // Trying again cannot help, so the text goes back to being a draft.
          _refusals[message.place] = e;
          await _drop(userId, message);
          await _store.setDraft(userId!, message.place, message.text);
        } finally {
          _sendingId = null;
          _changed();
        }
      }
    } finally {
      _isRunning = false;
    }
  }

  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    _changes.dispose();
  }

  Future<void> _drop(String? userId, WaitingMessage message) async {
    if (userId == null) return;
    await _store.setOutbox(userId, _store.outbox(userId).where((j) => j['id'] != message.id).toList());
  }

  void _tryLater() {
    _timer?.cancel();
    if (!_isDisposed) _timer = Timer(_wait, flush);
  }

  void _changed() {
    if (!_isDisposed) _changes.value++;
  }
}
