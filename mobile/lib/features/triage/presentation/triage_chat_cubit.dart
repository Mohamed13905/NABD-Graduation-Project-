import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/outbox/outbox.dart';
import '../data/triage_repository.dart';

enum OutgoingStep {
  none,
  sending,

  /// Not on the server, as far as the app knows.
  failed,

  /// In the outbox, which sends it once the server can be reached.
  waiting,

  /// Saved, but the AI did not answer.
  unanswered,
}

class TriageChatState {
  const TriageChatState({this.conversation, this.failure, this.outgoing, this.step = OutgoingStep.none, this.sendFailure});

  final ConversationDto? conversation;

  /// Why the conversation could not be loaded.
  final ApiFailure? failure;
  final OutgoingMessage? outgoing;
  final OutgoingStep step;
  final ApiFailure? sendFailure;

  bool get isOpen => conversation?.status == ConversationStatus.inProgress && !conversation!.isEmergency;

  /// A message that is not in [conversation] yet.
  bool get showsOutgoing => step == OutgoingStep.sending || step == OutgoingStep.failed || step == OutgoingStep.waiting;
  bool get canWrite => isOpen && !showsOutgoing;
  bool get canEnd => canWrite && conversation!.messages.any((m) => m.role == MessageRole.patient);
}

class TriageChatCubit extends Cubit<TriageChatState> {
  TriageChatCubit(this._triage, this._outbox, this.id, {required this.clearDraft}) : super(const TriageChatState()) {
    _triage.changes.addListener(load);
    _outbox.changes.addListener(_onOutbox);
    _onOutbox();
    load();
  }

  final TriageRepository _triage;
  final Outbox _outbox;
  final String id;

  /// Called once the server has the message, even if the page has closed by then. Until then the draft stays.
  final void Function() clearDraft;

  /// The outbox owns the message, also while it is sending it.
  bool _isInOutbox = false;

  Future<void> load() async {
    if (state.step == OutgoingStep.sending && !_isInOutbox) return;
    try {
      final conversation = await _triage.get(id);
      // A message may have been sent meanwhile, and its answer is newer.
      if (state.step == OutgoingStep.sending && !_isInOutbox) return;
      final next = TriageChatState(conversation: conversation, outgoing: state.outgoing, step: state.step, sendFailure: state.sendFailure);
      _show(state.step == OutgoingStep.none ? _withUnanswered(next) : next);
    } on ApiFailure catch (e) {
      if (state.conversation == null) _show(TriageChatState(failure: e, outgoing: state.outgoing, step: state.step));
    }
  }

  /// Returns whether the message was sent now. False means the caller keeps the text.
  bool send(String text, [PickedFile? file]) {
    if (!state.canWrite || (text.trim().isEmpty && file == null)) return false;
    _deliver(OutgoingMessage(text: text.trim(), file: file));
    return true;
  }

  Future<void> retry() async {
    if (_isInOutbox) return _outbox.flush();
    if (state.outgoing case final outgoing? when state.step != OutgoingStep.sending) await _deliver(outgoing);
  }

  /// Gives up a failed message. It may have arrived after all, so the conversation is read again.
  Future<void> discard() async {
    if (state.step != OutgoingStep.failed && state.step != OutgoingStep.waiting) return;
    if (_isInOutbox) {
      _isInOutbox = false;
      if (_outbox.at(id) case final message?) await _outbox.remove(message);
    }
    clearDraft();
    _show(TriageChatState(conversation: state.conversation));
    await load();
  }

  /// Throws an [ApiFailure].
  Future<void> end() async => _show(TriageChatState(conversation: await _triage.end(id)));

  Future<void> _deliver(OutgoingMessage message) async {
    _show(TriageChatState(conversation: state.conversation, outgoing: message, step: OutgoingStep.sending));
    try {
      final sent = await _triage.send(id, message);
      clearDraft();
      _show(
        sent.aiAvailable
            ? TriageChatState(conversation: sent.conversation)
            : TriageChatState(conversation: sent.conversation, outgoing: message, step: OutgoingStep.unanswered),
      );
    } on ApiFailure catch (e) {
      if (message.file == null && Outbox.canWait(e)) {
        return _outbox.add(WaitingMessage(id: message.clientMessageId, kind: OutboxKind.triage, place: id, text: message.text));
      }
      _show(TriageChatState(conversation: state.conversation, outgoing: message, step: OutgoingStep.failed, sendFailure: e));
      // It ended elsewhere, such as on the website.
      if (e.code == 'conversation.ended') await load();
    }
  }

  void _onOutbox() {
    final waiting = _outbox.at(id);
    if (waiting != null) {
      _isInOutbox = true;
      _show(
        TriageChatState(
          conversation: state.conversation,
          failure: state.failure,
          outgoing: OutgoingMessage(text: waiting.text, id: waiting.id),
          step: _outbox.isSending(waiting) ? OutgoingStep.sending : OutgoingStep.waiting,
        ),
      );
    } else if (_isInOutbox) {
      _isInOutbox = false;
      final refusal = _outbox.takeRefusal(id);
      _show(
        refusal == null
            ? TriageChatState(conversation: state.conversation)
            : TriageChatState(conversation: state.conversation, outgoing: state.outgoing, step: OutgoingStep.failed, sendFailure: refusal),
      );
      load();
    }
  }

  /// The patient's last message may be saved without an answer, such as when the app closed meanwhile.
  /// Sending it again with its own id asks the AI once more.
  static TriageChatState _withUnanswered(TriageChatState next) {
    final last = next.conversation!.messages.lastOrNull;
    if (!next.isOpen || last == null || last.role != MessageRole.patient || last.clientMessageId == null) return next;
    return TriageChatState(
      conversation: next.conversation,
      outgoing: OutgoingMessage(text: last.text ?? '', id: last.clientMessageId, attachmentId: last.attachment?.id),
      step: OutgoingStep.unanswered,
    );
  }

  @override
  Future<void> close() {
    _outbox.changes.removeListener(_onOutbox);
    _triage.changes.removeListener(load);
    return super.close();
  }

  /// Answers can arrive after the page closed.
  void _show(TriageChatState next) {
    if (!isClosed) emit(next);
  }
}
