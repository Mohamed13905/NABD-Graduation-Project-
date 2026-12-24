import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../contracts/care_dtos.dart';
import '../error/api_failure.dart';
import '../files/file_opener.dart';
import '../files/picked_file.dart';
import '../l10n/generated/app_localizations.dart';
import '../network/api_client.dart';
import '../theme/app_theme.dart';
import 'forms.dart';

/// Asks where the file comes from, then opens it. Null when cancelled. Throws an [ApiFailure].
Future<PickedFile?> chooseFile(BuildContext context) async {
  final l10n = L10n.of(context);
  final chooser = context.read<FileChooser>();
  final source = await showModalBottomSheet<FileSourceKind>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (kind, icon, label) in [
            (FileSourceKind.camera, Icons.photo_camera_outlined, l10n.takePhoto),
            (FileSourceKind.gallery, Icons.photo_outlined, l10n.choosePhoto),
            (FileSourceKind.pdf, Icons.picture_as_pdf_outlined, l10n.choosePdf),
          ])
            ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(context, kind)),
        ],
      ),
    ),
  );
  return source == null ? null : chooser.pick(source);
}

/// What to call a file in a list: "Photo", "Voice note", or its name.
String attachmentLabel(AttachmentDto file, L10n l10n) => switch (file.contentType.split('/').first) {
  'image' => l10n.photo,
  'audio' => l10n.voiceNote,
  'video' => l10n.video,
  _ => file.fileName,
};

/// A file in a chat. Images open here, and the rest in the phone's own app for them. The server checks access to each file.
class AttachmentChip extends StatefulWidget {
  const AttachmentChip(this.file, {super.key});

  final AttachmentDto file;

  @override
  State<AttachmentChip> createState() => _AttachmentChipState();
}

class _AttachmentChipState extends State<AttachmentChip> {
  bool _opening = false;

  Future<void> _open() async {
    final api = context.read<ApiClient>();
    final opener = context.read<FileOpener>();
    setState(() => _opening = true);
    try {
      await opener.open(widget.file, await api.bytes('/files/${widget.file.id}'));
    } on ApiFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message(L10n.of(context)))));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.file;
    final kind = file.contentType.split('/').first;
    return ActionChip(
      avatar: _opening
          ? const Padding(padding: EdgeInsets.all(3), child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(switch (kind) {
              'image' => Icons.image_outlined,
              'audio' => Icons.mic_none,
              'video' => Icons.videocam_outlined,
              _ => Icons.insert_drive_file_outlined,
            }, size: 18),
      label: Text(file.fileName, overflow: TextOverflow.ellipsis),
      onPressed: _opening
          ? null
          : kind == 'image'
          ? () => showDialog<void>(context: context, builder: (_) => _ImageDialog(file))
          : _open,
    );
  }
}

class _ImageDialog extends StatefulWidget {
  const _ImageDialog(this.file);

  final AttachmentDto file;

  @override
  State<_ImageDialog> createState() => _ImageDialogState();
}

class _ImageDialogState extends State<_ImageDialog> {
  late final Future<Uint8List> _bytes = context.read<ApiClient>().bytes('/files/${widget.file.id}');

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    child: Scaffold(
      appBar: AppBar(title: Text(widget.file.fileName, overflow: TextOverflow.ellipsis)),
      body: Center(
        child: FutureBuilder(
          future: _bytes,
          builder: (context, snapshot) {
            if (snapshot.error case final error?) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: ErrorNote(error is ApiFailure ? error : const ApiFailure(FailureKind.unexpected)),
              );
            }
            if (!snapshot.hasData) return const CircularProgressIndicator();
            return InteractiveViewer(maxScale: 6, child: Image.memory(snapshot.requireData));
          },
        ),
      ),
    ),
  );
}

/// The chosen file above the message field, before it is sent.
class PendingFileChip extends StatelessWidget {
  const PendingFileChip({super.key, required this.file, this.onRemove});

  final PickedFile file;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => InputChip(
    avatar: Icon(Icons.attach_file, size: 18, color: context.nabd.accent),
    label: Text(file.name, overflow: TextOverflow.ellipsis),
    onDeleted: onRemove,
    deleteButtonTooltipMessage: L10n.of(context).removeFile,
  );
}
