import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../error/api_failure.dart';
import '../files/picked_file.dart';
import '../l10n/generated/app_localizations.dart';
import '../session/session_manager.dart';
import '../storage/local_store.dart';
import 'attachments.dart';
import 'auto_text.dart';
import 'forms.dart';

/// The message field with its file button. Unsent text is kept as a draft.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.place,
    required this.hint,
    required this.enabled,
    required this.onSend,
    this.quickTexts = const [],
  });

  /// Names the draft, such as the conversation's id. Whoever sends the message clears it once the server has it.
  final String place;
  final String hint;
  final bool enabled;

  /// Returns whether the message is on its way. If not, the text stays.
  final bool Function(String text, PickedFile? file) onSend;

  /// They fill the field rather than send, so a slip of the finger cannot start an emergency.
  final List<String> quickTexts;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  late final _store = context.read<LocalStore>();
  late final _userId = context.read<SessionManager>().user.value!.id;
  late final _text = TextEditingController(text: _store.draft(_userId, widget.place));
  PickedFile? _file;
  ApiFailure? _failure;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _keepDraft() => _store.setDraft(_userId, widget.place, _text.text);

  void _setFile(PickedFile? file) => setState(() {
    _file = file;
    _failure = null;
  });

  Future<void> _attach() async {
    try {
      final file = await chooseFile(context);
      if (mounted && file != null) _setFile(file);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _failure = e);
    }
  }

  void _send() {
    if (!widget.onSend(_text.text, _file)) return;
    _text.clear();
    _setFile(null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_failure case final failure?) ...[ErrorNote(failure), const SizedBox(height: 8)],
          if (widget.quickTexts.isNotEmpty && widget.enabled)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                spacing: 8,
                children: [
                  for (final quick in widget.quickTexts)
                    ActionChip(
                      label: Text(quick),
                      onPressed: () {
                        _text.text = _text.text.isEmpty ? quick : '${_text.text} $quick';
                        _keepDraft();
                      },
                    ),
                ],
              ),
            ),
          if (_file case final file?)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: PendingFileChip(file: file, onRemove: () => _setFile(null)),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(tooltip: l10n.attach, onPressed: widget.enabled ? _attach : null, icon: const Icon(Icons.attach_file)),
              Expanded(
                child: ListenableBuilder(
                  listenable: _text,
                  builder: (context, _) => TextField(
                    controller: _text,
                    textDirection: directionOf(_text.text),
                    enabled: widget.enabled,
                    minLines: 1,
                    maxLines: 4,
                    // The server's limit.
                    maxLength: 4000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(hintText: widget.hint, counterText: '', isDense: true),
                    onChanged: (_) => _keepDraft(),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filled(tooltip: l10n.send, onPressed: widget.enabled ? _send : null, icon: const Icon(Icons.send)),
            ],
          ),
        ],
      ),
    );
  }
}
