import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/json.dart';
import '../../../core/contracts/message_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/outbox/outbox.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/storage/local_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/chat_bubble.dart';
import '../../../core/widgets/chat_composer.dart';
import '../../../core/widgets/forms.dart';
import '../data/message_repository.dart';
import 'message_parts.dart';
import 'thread_cubit.dart';

/// One conversation between a patient and a doctor.
class ThreadPage extends StatelessWidget {
  const ThreadPage({super.key, required this.otherId});

  /// The doctor for a patient, or the patient for a doctor.
  final String otherId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final store = context.read<LocalStore>();
      final userId = context.read<SessionManager>().user.value!.id;
      return ThreadCubit(
        context.read<MessageRepository>(),
        context.read<Outbox>(),
        otherId,
        clearDraft: () => store.setDraft(userId, otherId, ''),
      );
    },
    child: const _Thread(),
  );
}

class _Thread extends StatefulWidget {
  const _Thread();

  @override
  State<_Thread> createState() => _ThreadState();
}

class _ThreadState extends State<_Thread> {
  late final _cubit = context.read<ThreadCubit>();
  late final _messages = context.read<MessageRepository>();
  late final _lifecycle = AppLifecycleListener(onResume: _cubit.load);
  final _scroll = ScrollController();
  Timer? _settle;
  LocalizedText? _name;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _scroll.addListener(_seenSoon);
    _loadName();
  }

  /// Also runs when a page above this one closes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.of(context)?.isCurrent ?? false) _seenSoon();
  }

  @override
  void dispose() {
    _settle?.cancel();
    _scroll.dispose();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _loadName() async {
    try {
      final thread = (await _messages.threads()).where((t) => _messages.otherIdOf(t) == _cubit.otherId).firstOrNull;
      if (mounted && thread != null) setState(() => _name = _messages.otherNameOf(thread));
    } on ApiFailure {
      // The messages themselves show what is wrong.
    }
  }

  /// "Read" means the newest message stayed on the screen for a moment, with this page on top and the app open.
  void _seenSoon() {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 400), () {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      final isOpen = lifecycle == null || lifecycle == AppLifecycleState.resumed;
      if (!mounted || !isOpen || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
      // The list is reversed, so its start is the newest message.
      if (_scroll.hasClients && _scroll.offset < 40) _cubit.markRead();
    });
  }

  bool _send(String text, PickedFile? file) {
    final isOnItsWay = _cubit.send(text, file);
    if (isOnItsWay && _scroll.hasClients) _scroll.jumpTo(0);
    return isOnItsWay;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_name?.of(l10n.localeName) ?? l10n.messagesTitle, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: BlocConsumer<ThreadCubit, ThreadState>(
          listener: (_, _) => _seenSoon(),
          builder: (context, state) => Column(
            children: [
              Expanded(
                child: switch (state.messages) {
                  null => _Loading(state.failure, _cubit.load),
                  [] when state.outgoing == null => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.firstMessage,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.nabd.muted),
                      ),
                    ),
                  ),
                  final messages => ListView.builder(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length + 1,
                    itemBuilder: (_, i) {
                      if (i == 0) return state.outgoing == null ? const SizedBox.shrink() : _Outgoing(state);
                      final m = messages[messages.length - i];
                      return _Message(m, isMine: _messages.isMine(m), key: ValueKey(m.id));
                    },
                  ),
                },
              ),
              if (state.messages != null)
                ChatComposer(place: _cubit.otherId, hint: l10n.writeMessage, enabled: state.canWrite, onSend: _send),
            ],
          ),
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading(this.failure, this.retry);

  final ApiFailure? failure;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Center(
    child: failure == null
        ? const CircularProgressIndicator()
        : Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ErrorNote(failure!),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: retry, child: Text(L10n.of(context).retry)),
              ],
            ),
          ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.message, {super.key, required this.isMine});

  final DirectMessageDto message;
  final bool isMine;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      spacing: 4,
      children: [
        ChatBubble(isMine: isMine, text: message.text, attachment: message.attachment),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text(chatTime(message.sentAt, L10n.of(context)), style: context.text.labelSmall!.copyWith(color: context.nabd.muted)),
            if (isMine) ReadReceipt(message),
          ],
        ),
      ],
    ),
  );
}

/// The message on its way, or the choice after it failed.
class _Outgoing extends StatelessWidget {
  const _Outgoing(this.state);

  final ThreadState state;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final cubit = context.read<ThreadCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 4,
      children: [
        ChatBubble(isMine: true, text: state.outgoing!.text, file: state.outgoing!.file),
        if (state.isSending) Text(l10n.sending, style: context.text.labelSmall!.copyWith(color: context.nabd.muted)),
        if ((state.sendFailure != null || state.isWaiting) && !state.isSending) ...[
          if (state.sendFailure case final failure?) ErrorNote(failure) else Note(l10n.waitingToSend),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              TextButton(onPressed: cubit.discard, child: Text(l10n.delete)),
              FilledButton(onPressed: cubit.retry, child: Text(state.isWaiting ? l10n.sendNow : l10n.retry)),
            ],
          ),
        ],
      ],
    );
  }
}
