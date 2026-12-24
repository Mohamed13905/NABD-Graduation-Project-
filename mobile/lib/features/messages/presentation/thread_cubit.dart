import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/message_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/live/live_service.dart';
import '../../../core/outbox/outbox.dart';
import '../data/message_repository.dart';

class ThreadState {
  const ThreadState({this.messages, this.failure, this.outgoing, this.isSending = false, this.isWaiting = false, this.sendFailure});

  /// Null until loaded.
  final List<DirectMessageDto>? messages;

  /// Why they could not be loaded.
  final ApiFailure? failure;

  /// A message that is not in [messages] yet.
  final DirectOutgoing? outgoing;
  final bool isSending;

  /// The message is in the outbox, which sends it once the server can be reached.
  final bool isWaiting;
  final ApiFailure? sendFailure;

  bool get canWrite => messages != null && outgoing == null;

  ThreadState withMessages(List<DirectMessageDto> next) =>
      ThreadState(messages: next, outgoing: outgoing, isSending: isSending, isWaiting: isWaiting, sendFailure: sendFailure);
}

/// One open conversation. Live events tell it when to read the messages again, and receipts apply at once.
class ThreadCubit extends Cubit<ThreadState> {
  ThreadCubit(this._repository, this._outbox, this.otherId, {required this.clearDraft}) : super(const ThreadState()) {
    _subscription = _repository.live.listen(_onLive);
    _outbox.changes.addListener(_onOutbox);
    _onOutbox();
    load();
  }

  final MessageRepository _repository;
  final Outbox _outbox;

  /// The doctor for a patient, or the patient for a doctor.
  final String otherId;

  /// Called once the server has the message. Until then the draft stays.
  final void Function() clearDraft;

  late final StreamSubscription<void> _subscription;

  /// What was there before the message on its way, so its arrival can be recognised.
  Set<String> _known = const {};
  Future<void>? _loading;
  bool _loadAgain = false;
  bool _marking = false;

  Future<void> load() {
    if (_loading != null) _loadAgain = true;
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  /// Returns whether the message is on its way. False means the caller keeps the text.
  bool send(String text, [PickedFile? file]) {
    if (!state.canWrite || (text.trim().isEmpty && file == null)) return false;
    _known = {for (final m in state.messages!) m.id};
    _deliver(DirectOutgoing(text.trim(), file));
    return true;
  }

  /// The first try may have arrived even though its answer did not, so this looks before sending again.
  Future<void> retry() async {
    if (state.isWaiting) return _outbox.flush();
    final message = state.outgoing;
    if (message == null || state.isSending) return;
    _show(ThreadState(messages: state.messages, outgoing: message, isSending: true));
    try {
      final messages = await _repository.messages(otherId);
      if (_hasArrived(message, messages)) {
        clearDraft();
        _show(ThreadState(messages: messages));
      } else {
        await _deliver(message);
      }
    } on ApiFailure catch (e) {
      _show(ThreadState(messages: state.messages, outgoing: message, sendFailure: e));
    }
  }

  Future<void> discard() async {
    if (state.isSending) return;
    if (_outbox.at(otherId) case final waiting? when state.isWaiting) {
      _show(ThreadState(messages: state.messages));
      await _outbox.remove(waiting);
    }
    clearDraft();
    _show(ThreadState(messages: state.messages));
    await load();
  }

  /// Call while the newest message is on screen.
  Future<void> markRead() async {
    final last = state.messages?.where((m) => !_repository.isMine(m) && m.status != MessageStatus.read).lastOrNull;
    if (last == null || _marking) return;
    _marking = true;
    try {
      await _repository.markRead(last.id);
      _marking = false;
      _receipt({
        for (final m in state.messages!)
          if (!_repository.isMine(m) && !m.sentAt.isAfter(last.sentAt)) m.id,
      }, readAt: DateTime.now().toUtc());
    } on ApiFailure {
      // The next scroll, message or return to the app tries again.
    } finally {
      _marking = false;
    }
  }

  @override
  Future<void> close() {
    _outbox.changes.removeListener(_onOutbox);
    _subscription.cancel();
    return super.close();
  }

  Future<void> _load() async {
    do {
      _loadAgain = false;
      try {
        _showLoaded(await _repository.messages(otherId));
      } on ApiFailure catch (e) {
        if (state.messages == null) {
          _show(ThreadState(failure: e, outgoing: state.outgoing, isSending: state.isSending, isWaiting: state.isWaiting));
        }
      }
      // Something changed while this was loading.
    } while (_loadAgain && !isClosed);
  }

  void _showLoaded(List<DirectMessageDto> messages) {
    final outgoing = state.outgoing;
    if (state.isWaiting) {
      // It may have arrived without its answer. The outbox checks that, and until then it is shown once, as waiting.
      final after = messages.indexWhere((m) => m.id == _outbox.at(otherId)?.after);
      _show(
        state.withMessages([
          for (final (i, m) in messages.indexed)
            if (i <= after || !_repository.isMine(m) || m.text != outgoing!.text) m,
        ]),
      );
    } else if (state.isSending) {
      // The live event can come before the answer. The message is still shown as being sent.
      _show(state.withMessages([...messages.where((m) => !_isNew(m))]));
    } else if (outgoing != null && _hasArrived(outgoing, messages)) {
      clearDraft();
      _show(ThreadState(messages: messages));
    } else {
      _show(state.withMessages(messages));
    }
  }

  /// Written by this user since the message on its way was started.
  bool _isNew(DirectMessageDto m) => _repository.isMine(m) && !_known.contains(m.id);

  bool _hasArrived(DirectOutgoing outgoing, List<DirectMessageDto> messages) =>
      messages.any((m) => _isNew(m) && m.text == outgoing.text && m.attachment?.id == outgoing.attachmentId);

  Future<void> _deliver(DirectOutgoing message) async {
    _show(ThreadState(messages: state.messages, outgoing: message, isSending: true));
    try {
      final sent = await _repository.send(otherId, message);
      clearDraft();
      _show(ThreadState(messages: [...state.messages!.where((m) => m.id != sent.id), sent]));
      await load();
    } on ApiFailure catch (e) {
      if (message.file == null && Outbox.canWait(e)) {
        return _outbox.add(
          WaitingMessage(
            id: const Uuid().v4(),
            kind: OutboxKind.direct,
            place: otherId,
            text: message.text,
            after: state.messages!.where((m) => _known.contains(m.id)).lastOrNull?.id,
          ),
        );
      }
      _show(ThreadState(messages: state.messages, outgoing: message, sendFailure: e));
    }
  }

  void _onOutbox() {
    final waiting = _outbox.at(otherId);
    if (waiting != null) {
      _show(
        ThreadState(
          messages: state.messages,
          failure: state.failure,
          outgoing: DirectOutgoing(waiting.text),
          isSending: _outbox.isSending(waiting),
          isWaiting: true,
        ),
      );
    } else if (state.isWaiting) {
      final refusal = _outbox.takeRefusal(otherId);
      _known = {...?state.messages?.map((m) => m.id)};
      _show(ThreadState(messages: state.messages, outgoing: refusal == null ? null : state.outgoing, sendFailure: refusal));
      load();
    }
  }

  void _onLive(LiveEvent event) {
    if (event.isConnected) {
      load();
      return;
    }
    if (event.data[_repository.otherField] != otherId) return;
    if (event.name == 'MessageCreated') {
      load();
      return;
    }
    final ids = {for (final id in event.data['messageIds'] as List? ?? const []) id as String};
    DateTime? at(String key) => DateTime.tryParse('${event.data[key]}');
    _receipt(ids, deliveredAt: at('deliveredAt'), readAt: at('readAt'));
    // A list already on its way may be older than this receipt, and a message just sent may not be here yet.
    final here = {...?state.messages?.map((m) => m.id)};
    if (_loading != null || !here.containsAll(ids)) load();
  }

  void _receipt(Set<String> ids, {DateTime? deliveredAt, DateTime? readAt}) {
    final messages = state.messages;
    if (messages == null) return;
    _show(state.withMessages([for (final m in messages) ids.contains(m.id) ? m.withReceipt(deliveredAt: deliveredAt, readAt: readAt) : m]));
  }

  void _show(ThreadState next) {
    if (!isClosed) emit(next);
  }
}
