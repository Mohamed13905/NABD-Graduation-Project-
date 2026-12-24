import 'package:material_ui/material_ui.dart';

import '../contracts/care_dtos.dart';
import '../files/picked_file.dart';
import '../theme/app_theme.dart';
import '../voice/audio_message_bubble.dart';
import 'attachments.dart';
import 'auto_text.dart';

/// One message, sent or on its way.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.isMine, this.label, this.text, this.attachment, this.file, this.sentAt});

  ChatBubble.of(ChatMessageDto m, {Key? key, required bool isMine, String? label})
    : this(key: key, isMine: isMine, label: label, text: m.text, attachment: m.attachment, sentAt: label == null ? m.sentAt : null);

  /// On the side of the person holding the phone.
  final bool isMine;

  /// Who wrote it and when, above the text.
  final String? label;
  final String? text;
  final AttachmentDto? attachment;
  final PickedFile? file;

  /// Shown on voice notes. Leave it out where the time is already next to the bubble.
  final DateTime? sentAt;

  static bool _isAudio(String? contentType) => contentType?.startsWith('audio/') ?? false;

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
          if (_isAudio(attachment?.contentType) || _isAudio(file?.contentType))
            AudioMessageBubble(
              key: ValueKey(attachment?.id),
              attachment: attachment,
              file: file,
              sentAt: sentAt,
              color: isMine ? context.colors.onPrimaryContainer : context.colors.onSurface,
            )
          else ...[
            if (attachment != null) AttachmentChip(attachment!),
            if (file != null) PendingFileChip(file: file!),
          ],
        ],
      ),
    ),
  );
}
