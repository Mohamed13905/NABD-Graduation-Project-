import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/storage/local_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/submit_cubit.dart';
import 'review_cubit.dart';
import 'review_parts.dart';

/// Shows what the patient will receive, then sends the decision. It cannot be changed afterwards.
class DecisionPage extends StatefulWidget {
  const DecisionPage(this.action, {super.key});

  final ReviewAction action;

  @override
  State<DecisionPage> createState() => _DecisionPageState();
}

class _DecisionPageState extends State<DecisionPage> {
  late final _store = context.read<LocalStore>();
  late final _userId = context.read<SessionManager>().user.value!.id;
  late final _review = context.read<ReviewCubit>();
  late final _place = '${widget.action.wire}|${_review.id}';

  /// Editing starts from the AI's text. What the doctor typed is kept until it is sent.
  late final _text = TextEditingController(
    text: _store.draft(_userId, _place) ?? (widget.action == ReviewAction.edit ? _review.state.review!.aiResponse : null),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final navigator = Navigator.of(context);
    final sent = await context.read<SubmitCubit>().run(() => _review.decide(widget.action, text: _text.text.trim()));
    if (!sent) return;
    await _store.setDraft(_userId, _place, '');
    if (mounted) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final review = context.watch<ReviewCubit>().state.review!;
    final original = review.aiResponse;
    final (title, notice, button) = switch (widget.action) {
      ReviewAction.confirm => (l10n.actionConfirm, l10n.noticeConfirmed, l10n.sendConfirm),
      ReviewAction.edit => (l10n.actionEdit, l10n.noticeEdited, l10n.sendEdited),
      ReviewAction.requestAppointment => (l10n.actionAppointment, l10n.noticeRequired, l10n.sendAppointment),
    };
    return Scaffold(
      appBar: AppBar(title: Text(title, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.action != ReviewAction.requestAppointment)
              ReviewSection(widget.action == ReviewAction.confirm ? l10n.aiResponse : l10n.originalNotSent, [?original]),
            if (widget.action == ReviewAction.confirm)
              Text(l10n.confirmExplain)
            else
              ListenableBuilder(
                listenable: _text,
                builder: (context, _) => TextField(
                  controller: _text,
                  textDirection: directionOf(_text.text),
                  minLines: widget.action == ReviewAction.edit ? 6 : 3,
                  maxLines: null,
                  // The server's limit.
                  maxLength: 4000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: widget.action == ReviewAction.edit ? l10n.yourResponse : l10n.reasonStaffOnly,
                    alignLabelWithHint: true,
                  ),
                  onChanged: (text) => _store.setDraft(_userId, _place, text),
                ),
              ),
            const SizedBox(height: 16),
            Text(l10n.patientNotified, style: context.text.labelLarge),
            const SizedBox(height: 4),
            Text(notice, style: TextStyle(color: context.nabd.muted)),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: _text,
              builder: (context, _) {
                final text = _text.text.trim();
                final isReady = switch (widget.action) {
                  ReviewAction.confirm => original != null,
                  // The server refuses an unchanged text. That is a confirmation.
                  ReviewAction.edit => text.isNotEmpty && text != original?.trim(),
                  ReviewAction.requestAppointment => text.isNotEmpty,
                };
                final isWaiting = review.status == ConversationStatus.pendingDoctorReview;
                return SubmitButton(label: button, onPressed: isReady && isWaiting ? _send : null);
              },
            ),
          ],
        ),
      ),
    );
  }
}
