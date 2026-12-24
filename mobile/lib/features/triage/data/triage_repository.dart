import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/json.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/session_manager.dart';

/// One message on its way. Sending it again uses the same id, so the server never stores it twice.
class OutgoingMessage {
  OutgoingMessage({required this.text, this.file, this.attachmentId, String? id}) : clientMessageId = id ?? const Uuid().v4();

  final String clientMessageId;
  final String text;
  final PickedFile? file;

  /// Set once the file is uploaded, so a second try does not upload it again.
  String? attachmentId;
}

/// The patient's AI conversations, under /api/conversations.
///
/// Each belongs to one specialty for good. The server adds the clinic and the specialty's own documents,
/// so an answer can never come from another specialty. The app never calls n8n or the AI itself.
class TriageRepository {
  TriageRepository(this._api, this._session) {
    _session.user.addListener(_onUser);
  }

  /// The server waits up to a minute for the AI.
  static const _aiTimeout = Duration(seconds: 90);

  final ApiClient _api;
  final SessionManager _session;

  /// Conversations last seen without an emergency.
  final _calm = <String>{};
  final _changes = ValueNotifier(0);
  final _emergency = ValueNotifier<ConversationDto?>(null);

  /// Changes whenever a conversation did.
  Listenable get changes => _changes;

  /// A conversation that has just become an emergency. It is set wherever the user is in the app,
  /// because the answer may arrive after they left the chat.
  ValueListenable<ConversationDto?> get emergency => _emergency;

  /// Something changed on the server, such as a doctor's decision. Screens read it again.
  void refresh() => _changes.value++;

  void emergencyShown() => _emergency.value = null;

  Future<List<ConversationSummaryDto>> list() => _api.get('/conversations', (j) => parseList(j, ConversationSummaryDto.fromJson));

  Future<ConversationDto> get(String id) async => _seen(await _api.get('/conversations/$id', _parse));

  Future<ConversationDto> start(String specialtyKey, String language) async =>
      _changed(await _api.post('/conversations', _parse, body: {'specialtyKey': specialtyKey, 'language': language}));

  /// The answer says whether the AI replied. If not, send the same [message] again.
  Future<SentMessageDto> send(String id, OutgoingMessage message) async {
    if (message.file case final file? when message.attachmentId == null) {
      message.attachmentId = await _api.post('/conversations/$id/attachments', (j) => (j as Json).read<String>('id'), body: file.toForm());
    }
    final sent = await _api.post(
      '/conversations/$id/messages',
      (j) => SentMessageDto.fromJson(j as Json),
      body: {
        'clientMessageId': message.clientMessageId,
        'text': message.text.isEmpty ? null : message.text,
        'attachmentId': message.attachmentId,
      },
      timeout: _aiTimeout,
    );
    _changed(sent.conversation);
    return sent;
  }

  /// Ends the chat. The server writes the summary and puts it in the doctors' inbox as `pending_doctor_review`.
  Future<ConversationDto> end(String id) async => _changed(await _api.post('/conversations/$id/end', _parse));

  void dispose() {
    _session.user.removeListener(_onUser);
    _changes.dispose();
    _emergency.dispose();
  }

  static ConversationDto _parse(dynamic j) => ConversationDto.fromJson(j as Json);

  ConversationDto _changed(ConversationDto c) {
    // An answer may arrive after signing out.
    if (_session.user.value != null) {
      _seen(c);
      _changes.value++;
    }
    return c;
  }

  ConversationDto _seen(ConversationDto c) {
    if (!c.isEmergency) {
      _calm.add(c.id);
    } else if (_calm.remove(c.id)) {
      _emergency.value = c;
    }
    return c;
  }

  void _onUser() {
    if (_session.user.value != null) return;
    _calm.clear();
    _emergency.value = null;
  }
}
