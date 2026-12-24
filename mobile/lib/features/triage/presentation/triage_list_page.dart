import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/status_badge.dart';
import '../../clinic/clinic_cubit.dart';
import '../data/triage_repository.dart';
import 'emergency.dart';

/// The patient's conversations, newest first.
class TriageListPage extends StatelessWidget {
  const TriageListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final triage = context.read<TriageRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.triageTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/patient/triage/new'),
        icon: const Icon(Icons.add),
        label: Text(l10n.newConversation),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const EmergencyBar(),
            Expanded(
              child: LoadView<List<ConversationSummaryDto>>(
                load: triage.list,
                refresh: triage.changes,
                builder: (context, items, reload) => RefreshIndicator(
                  onRefresh: reload,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      Text(l10n.previousChats, style: context.text.titleMedium),
                      const SizedBox(height: 12),
                      if (items.isEmpty) Text(l10n.noConversations, style: TextStyle(color: context.nabd.muted)),
                      for (final item in items) ...[_ConversationTile(item), const SizedBox(height: 10)],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile(this.item);

  final ConversationSummaryDto item;

  @override
  Widget build(BuildContext context) {
    final language = L10n.of(context).localeName;
    final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () => context.go('/patient/triage/${item.id}'),
        leading: item.isEmergency
            ? Icon(Icons.warning_amber_rounded, color: context.colors.error)
            : Icon(Icons.chat_bubble_outline, color: context.nabd.accent),
        title: Text(item.specialtyName.of(language)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [StatusBadge(item.status), Text(clock.day(item.lastActivityAt, language))],
          ),
        ),
      ),
    );
  }
}
