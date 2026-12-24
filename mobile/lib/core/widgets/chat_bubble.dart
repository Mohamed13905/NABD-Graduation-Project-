import 'package:material_ui/material_ui.dart';

import '../contracts/care_dtos.dart';
import '../files/picked_file.dart';
import '../theme/app_theme.dart';
import 'attachments.dart';
import 'auto_text.dart';

/// One message, sent or on its way.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.isMine, this.label, this.text, this.attachment, this.file});

  ChatBubble.of(ChatMessageDto m, {Key? key, required bool isMine, String? label})
    : this(key: key, isMine: isMine, label: label, text: m.text, attachment: m.attachment);

  /// On the side of the person holding the phone.
  final bool isMine;

  /// Who wrote it and when, above the text.
  final String? label;
  final String? text;
  final AttachmentDto? attachment;
  final PickedFile? file;

  @override
  Widget build(BuildContext context) => Align(
    alignment: isMine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
    child: Container(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMine ? context.colors.primaryContainer : context.colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null)
            Text(label!, style: context.text.labelSmall!.copyWith(color: isMine ? context.colors.onPrimaryContainer : context.nabd.muted)),
          if (text != null && text!.isNotEmpty)
            AutoText(
              text!,
              style: context.text.bodyMedium!.copyWith(color: isMine ? context.colors.onPrimaryContainer : context.colors.onSurface),
            ),
          if (attachment != null) AttachmentChip(attachment!),
          if (file != null) PendingFileChip(file: file!),
        ],
      ),
    ),
  );
}
