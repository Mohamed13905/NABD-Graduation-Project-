import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/message_dtos.dart';
import '../../../app/home_nav_bar.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/attachments.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/load_view.dart';
import '../data/message_repository.dart';
import 'message_parts.dart';

/// Everyone the user may write to, for both roles.
class ThreadListPage extends StatefulWidget {
  const ThreadListPage({super.key});

  @override
  State<ThreadListPage> createState() => _ThreadListPageState();
}

class _ThreadListPageState extends State<ThreadListPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final messages = context.read<MessageRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.messagesTitle)),
      bottomNavigationBar: const HomeNavBar(HomeTab.chats),
      body: SafeArea(
        child: LoadView<List<MessageThreadDto>>(
          load: messages.threads,
          refresh: messages.changes,
          builder: (context, all, reload) {
            final find = _search.trim().toLowerCase();
            final shown = [
              for (final t in all)
                if (messages.otherNameOf(t) case final name when '${name.of('en')} ${name.of('ar')}'.toLowerCase().contains(find)) t,
            ];
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 12),
                children: [
                  if (all.isEmpty) _Empty(isDoctor: messages.isDoctor),
                  if (all.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: TextField(
                        textDirection: directionOf(_search),
                        decoration: InputDecoration(hintText: l10n.searchName, prefixIcon: const Icon(Icons.search), isDense: true),
                        onChanged: (text) => setState(() => _search = text),
                      ),
                    ),
                  if (all.isNotEmpty && shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.noMatches,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.nabd.muted),
                      ),
                    ),
                  for (final t in shown) _ThreadTile(t),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.isDoctor});

  final bool isDoctor;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.chat_bubble_outline, size: 56, color: context.nabd.accent),
          const SizedBox(height: 16),
          Text(isDoctor ? l10n.noThreadsDoctor : l10n.noThreadsPatient, textAlign: TextAlign.center),
          if (!isDoctor) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: () => context.go('/patient/book'), child: Text(l10n.bookTitle)),
          ],
        ],
      ),
    );
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile(this.thread);

  final MessageThreadDto thread;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final messages = context.read<MessageRepository>();
    final name = messages.otherNameOf(thread).of(l10n.localeName);
    final last = thread.lastMessage;
    final hasUnread = thread.unread > 0;
    final preview = last == null
        ? l10n.noMessages
        : last.text.isNotEmpty
        ? last.text
        : last.attachment == null
        ? ''
        : attachmentLabel(last.attachment!, l10n);
    return ListTile(
      onTap: () => context.go('${messages.isDoctor ? '/doctor' : '/patient'}/messages/${messages.otherIdOf(thread)}'),
      leading: CircleAvatar(
        backgroundColor: context.colors.primaryContainer,
        foregroundColor: context.colors.onPrimaryContainer,
        child: const Icon(Icons.person_outline),
      ),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Row(
        children: [
          if (last != null && last.isFromDoctor == messages.isDoctor)
            Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: Text(l10n.you)),
          Flexible(
            child: Text(
              preview.replaceAll('\n', ' '),
              textDirection: directionOf(preview),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: hasUnread ? TextStyle(color: context.colors.onSurface) : null,
            ),
          ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 4,
        children: [
          if (thread.lastMessageAt case final at?)
            Text(chatTime(at, l10n), style: context.text.labelSmall!.copyWith(color: context.nabd.muted)),
          if (hasUnread)
            Badge(
              label: Text('${thread.unread}', semanticsLabel: l10n.messagesUnread(thread.unread)),
              backgroundColor: context.colors.primary,
              textColor: context.colors.onPrimary,
            ),
        ],
      ),
    );
  }
}
