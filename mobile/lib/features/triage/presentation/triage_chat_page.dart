import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/outbox/outbox.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/storage/local_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/chat_bubble.dart';
import '../../../core/widgets/chat_composer.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/triage_repository.dart';
import 'emergency.dart';
import 'triage_chat_cubit.dart';

/// One AI conversation: writing while it is open, and the doctor's answer afterwards.
class TriageChatPage extends StatelessWidget {
  const TriageChatPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final store = context.read<LocalStore>();
      final userId = context.read<SessionManager>().user.value!.id;
      return TriageChatCubit(
        context.read<TriageRepository>(),
        context.read<Outbox>(),
        id,
        clearDraft: () => store.setDraft(userId, id, ''),
      );
    },
    child: const _Chat(),
  );
}

class _Chat extends StatefulWidget {
  const _Chat();

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  /// The doctor may have answered while the app was in the background.
  late final _lifecycle = AppLifecycleListener(onResume: () => context.read<TriageChatCubit>().load());

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _end() async {
    final cubit = context.read<TriageChatCubit>();
    await showDialog<void>(
      context: context,
      builder: (_) => BlocProvider(create: (_) => SubmitCubit(), child: _EndDialog(cubit)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final state = context.watch<TriageChatCubit>().state;
    final conversation = state.conversation;
    return Scaffold(
      appBar: AppBar(
        title: Text(conversation?.specialtyName.of(l10n.localeName) ?? l10n.triageTitle, overflow: TextOverflow.ellipsis),
        actions: [
          if (state.isOpen)
            IconButton(tooltip: l10n.endConversation, onPressed: state.canEnd ? _end : null, icon: const Icon(Icons.check_circle_outline)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const EmergencyBar(),
            Expanded(
              child: conversation == null
                  ? _Loading(state.failure)
                  : ListView(
                      // Opens at the newest message.
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final widget in _content(context, state, conversation).reversed)
                          Padding(padding: const EdgeInsets.only(bottom: 12), child: widget),
                      ],
                    ),
            ),
            if (conversation != null && state.isOpen) ...[
              ChatComposer(
                place: conversation.id,
                hint: l10n.askAi,
                enabled: state.canWrite,
                quickTexts: [
                  if (conversation.messages.isEmpty) ...[l10n.quickHeadache, l10n.quickChestPain, l10n.quickSince, l10n.quickNoAllergies],
                ],
                onSend: context.read<TriageChatCubit>().send,
              ),
              if (state.canEnd) TextButton(onPressed: _end, child: Text(l10n.endConversation)),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.aiDisclaimer,
                textAlign: TextAlign.center,
                style: context.text.bodySmall!.copyWith(color: context.nabd.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, TriageChatState state, ConversationDto c) {
    final l10n = L10n.of(context);
    final cubit = context.read<TriageChatCubit>();
    final written = [
      for (final m in c.messages)
        if (m.role == MessageRole.patient && m.text != null) m.text!,
    ].join('\n');
    return [
      for (final m in c.messages) ...[
        // The panel below says the same, with the button.
        if (m.kind != MessageKind.emergencyGuidance) ChatBubble.of(m, isMine: m.role == MessageRole.patient),
        if (m.kind == MessageKind.outOfScope && state.isOpen)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => context.go('/patient/triage/new', extra: written),
              icon: const Icon(Icons.swap_horiz),
              label: Text(l10n.otherSpecialty),
            ),
          ),
      ],
      if (c.isEmergency) ...[const EmergencyPanel(), Text(l10n.chatStopped, style: TextStyle(color: context.colors.error))],
      if (c.hasAssessment && state.isOpen && !state.showsOutgoing) Note(l10n.assessmentReady),
      if (state.showsOutgoing) ChatBubble(isMine: true, text: state.outgoing!.text, file: state.outgoing!.file),
      if (state.step == OutgoingStep.sending) _Thinking(l10n.aiThinking),
      if (state.step == OutgoingStep.failed) ...[
        ErrorNote(state.sendFailure!),
        _Actions([
          TextButton(onPressed: cubit.discard, child: Text(l10n.delete)),
          FilledButton(onPressed: cubit.retry, child: Text(l10n.retry)),
        ]),
      ],
      if (state.step == OutgoingStep.waiting) ...[
        Note('${l10n.waitingToSend}\n${l10n.waitingEmergency}'),
        _Actions([
          TextButton(onPressed: cubit.discard, child: Text(l10n.delete)),
          FilledButton(onPressed: cubit.retry, child: Text(l10n.sendNow)),
        ]),
      ],
      if (state.step == OutgoingStep.unanswered && state.isOpen) ...[
        Note(l10n.aiMissed),
        _Actions([OutlinedButton(onPressed: cubit.retry, child: Text(l10n.retry))]),
      ],
      if (!state.isOpen) ...[Align(alignment: AlignmentDirectional.centerStart, child: StatusBadge(c.status)), _Outcome(c)],
    ];
  }
}

class _Loading extends StatelessWidget {
  const _Loading(this.failure);

  final ApiFailure? failure;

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
                OutlinedButton(onPressed: context.read<TriageChatCubit>().load, child: Text(L10n.of(context).retry)),
              ],
            ),
          ),
  );
}

class _Actions extends StatelessWidget {
  const _Actions(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(alignment: WrapAlignment.end, spacing: 8, children: children);
}

class _Thinking extends StatelessWidget {
  const _Thinking(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      children: [
        const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
        ),
      ],
    ),
  );
}

/// What a doctor decided, as far as the server releases it. Never the AI's own draft.
class _Outcome extends StatelessWidget {
  const _Outcome(this.conversation);

  final ConversationDto conversation;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = conversation;
    final notice = switch (c.status) {
      ConversationStatus.inProgress => null,
      // The emergency panel already says what to do.
      ConversationStatus.pendingDoctorReview => c.isEmergency ? null : '${l10n.endedTitle}\n${l10n.endedBody}',
      ConversationStatus.confirmed => l10n.noticeConfirmed,
      ConversationStatus.edited => l10n.noticeEdited,
      ConversationStatus.appointmentRequired => l10n.noticeRequired,
      ConversationStatus.appointmentPending => l10n.noticePending,
      ConversationStatus.appointmentConfirmed => l10n.noticeAppointment,
    };
    if (notice == null) return const SizedBox.shrink();
    final response = c.responseForPatient;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.doctorReview, style: context.text.titleMedium),
            const SizedBox(height: 6),
            Text(notice),
            if (response != null && response.isNotEmpty) ...[
              const Divider(height: 24),
              Text(
                c.status == ConversationStatus.edited ? l10n.doctorResponse : l10n.confirmedResponse,
                style: context.text.labelLarge!.copyWith(color: context.nabd.accent),
              ),
              const SizedBox(height: 6),
              AutoText(response),
            ],
            if (c.status == ConversationStatus.appointmentRequired) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => context.go('/patient/book?specialty=${c.specialtyKey}&conversation=${c.id}'),
                child: Text(l10n.bookTitle),
              ),
            ],
            if (c.status == ConversationStatus.appointmentPending || c.status == ConversationStatus.appointmentConfirmed) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => context.go('/patient/appointments'), child: Text(l10n.appointmentsTitle)),
            ],
          ],
        ),
      ),
    );
  }
}

class _EndDialog extends StatelessWidget {
  const _EndDialog(this.chat);

  final TriageChatCubit chat;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final submit = context.watch<SubmitCubit>().state;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.endQuestion),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.endBody),
          if (submit.failure case final failure?) ...[const SizedBox(height: 12), ErrorNote(failure)],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.keepChatting)),
        FilledButton(
          onPressed: submit.busy
              ? null
              : () async {
                  if (await context.read<SubmitCubit>().run(chat.end) && context.mounted) Navigator.pop(context);
                },
          child: Text(l10n.endConversation),
        ),
      ],
    );
  }
}
