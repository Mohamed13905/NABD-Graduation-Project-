import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/json.dart';
import '../../../core/contracts/message_dtos.dart';
import '../../../core/contracts/session_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/live/live_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/outbox/outbox.dart';
import '../../../core/session/session_manager.dart';

/// One message on its way.
class DirectOutgoing {
  DirectOutgoing(this.text, [this.file]);

  final String text;
  final PickedFile? file;

  /// Set once the file is uploaded, so a second try does not upload it again.
  String? attachmentId;
}

/// Messages between a patient and a doctor. Patients name the doctor and doctors the patient;
/// the server fills in the signed-in side and checks that the two may write to each other.
class MessageRepository {
  MessageRepository(this._api, this._session, Stream<LiveEvent> live) : live = live.where((e) => e.hub == LiveHub.chat) {
    _subscription = this.live.listen(_onLive);
  }

  final ApiClient _api;
  final SessionManager _session;
  final _changes = ValueNotifier(0);
  late final StreamSubscription<void> _subscription;

  /// `MessageCreated`, `MessageDelivered` and `MessagesRead`, and each new connection.
  final Stream<LiveEvent> live;

  /// Changes whenever the conversation list may have.
  Listenable get changes => _changes;

  UserDto? get _user => _session.user.value;

  /// The signed-in user is a doctor, so the other side is a patient.
  bool get isDoctor => _user?.role == UserRole.doctor;

  /// The field that names the other side.
  String get otherField => isDoctor ? 'patientId' : 'doctorId';

  String otherIdOf(MessageThreadDto t) => isDoctor ? t.patientId : t.doctorId;

  LocalizedText otherNameOf(MessageThreadDto t) => isDoctor ? t.patientName : t.doctorName;

  bool isMine(DirectMessageDto m) => m.isFromDoctor == isDoctor;

  /// Everyone the user has written with or may write to, latest first.
  Future<List<MessageThreadDto>> threads() => _api.get('/messages/threads', (j) => parseList(j, MessageThreadDto.fromJson));

  /// The latest 200, oldest first. This does not mark them read.
  Future<List<DirectMessageDto>> messages(String otherId) =>
      _api.get('/messages', (j) => parseList(j, DirectMessageDto.fromJson), query: {otherField: otherId});

  /// The server cannot recognise a repeated message, so check that it did not arrive before sending it again.
  Future<DirectMessageDto> send(String otherId, DirectOutgoing message) async {
    if (message.file case final file? when message.attachmentId == null) {
      message.attachmentId = await _api.post(
        '/messages/attachments',
        (j) => (j as Json).read<String>('id'),
        body: file.toForm({otherField: otherId}),
      );
    }
    final sent = await _api.post(
      '/messages',
      (j) => DirectMessageDto.fromJson(j as Json),
      body: {otherField: otherId, 'text': message.text.isEmpty ? null : message.text, 'attachmentId': message.attachmentId},
    );
    _changes.value++;
    return sent;
  }

  /// Sends a text from the outbox, unless an earlier try did arrive.
  Future<void> sendWaiting(WaitingMessage waiting) async {
    final all = await messages(waiting.place);
    final newer = all.skip(all.indexWhere((m) => m.id == waiting.after) + 1);
    if (newer.any((m) => isMine(m) && m.text == waiting.text && m.attachment == null)) return;
    await send(waiting.place, DirectOutgoing(waiting.text));
  }

  /// Marks everything the other side wrote, up to this message.
  Future<void> markRead(String lastReadMessageId) async {
    await _api.post('/chat/messages/read', noBody, body: {'lastReadMessageId': lastReadMessageId});
    _changes.value++;
  }

  void dispose() {
    _subscription.cancel();
    _changes.dispose();
  }

  void _onLive(LiveEvent event) {
    if (_user == null) return;
    if (event.isConnected) {
      // Everything that was waiting while the phone was away.
      _markDelivered(null);
    } else if (event.name == 'MessageCreated' && event.data['isFromDoctor'] != isDoctor) {
      _markDelivered([event.data['messageId'] as String]);
    }
    _changes.value++;
  }

  Future<void> _markDelivered(List<String>? ids) async {
    try {
      await _api.post('/chat/messages/delivered', noBody, body: {'messageIds': ids});
    } on ApiFailure {
      // The next connection marks everything that waits.
    }
  }
}
