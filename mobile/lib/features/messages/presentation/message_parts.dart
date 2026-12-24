import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/message_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';

/// The time today, "Yesterday", or the date, on the phone's clock.
String chatTime(DateTime time, L10n l10n, {DateTime? now}) {
  final at = time.toLocal();
  final today = now ?? DateTime.now();
  bool isDay(DateTime d) => DateUtils.isSameDay(at, d);
  if (isDay(today)) return DateFormat('HH:mm', 'en').format(at);
  if (isDay(DateTime(today.year, today.month, today.day - 1))) return l10n.yesterday;
  return DateFormat('d MMM', l10n.localeName).format(at);
}

/// One gray check for sent, two for delivered, and two in the clinic's colour for read.
class ReadReceipt extends StatelessWidget {
  const ReadReceipt(this.message, {super.key});

  final DirectMessageDto message;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final (label, at) = switch (message.status) {
      MessageStatus.sent => (l10n.receiptSent, null),
      MessageStatus.delivered => (l10n.receiptDelivered, message.deliveredAt),
      MessageStatus.read => (l10n.receiptRead, message.readAt),
    };
    final text = at == null ? label : '$label · ${chatTime(at, l10n)}';
    return Tooltip(
      message: text,
      child: TweenAnimationBuilder<Color?>(
        duration: const Duration(milliseconds: 300),
        tween: ColorTween(end: message.status == MessageStatus.read ? context.colors.primary : context.nabd.muted),
        builder: (_, color, _) =>
            Icon(message.status == MessageStatus.sent ? Icons.done : Icons.done_all, size: 16, color: color, semanticLabel: text),
      ),
    );
  }
}
