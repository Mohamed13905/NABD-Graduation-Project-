import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/widgets/count_card.dart';
import '../data/message_repository.dart';

/// Opens the messages from either home, and says how many are unread.
class MessagesCard extends StatelessWidget {
  const MessagesCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final messages = context.read<MessageRepository>();
    final isDoctor = messages.isDoctor;
    return CountCard(
      icon: Icons.mark_unread_chat_alt_outlined,
      title: l10n.messagesTitle,
      path: isDoctor ? '/doctor/messages' : '/patient/messages',
      changes: messages.changes,
      count: () async => (await messages.threads()).fold<int>(0, (sum, t) => sum + t.unread),
      text: (count) => count != null && count > 0
          ? l10n.messagesUnread(count)
          : isDoctor
          ? l10n.messagesCardDoctor
          : l10n.messagesCardPatient,
    );
  }
}
