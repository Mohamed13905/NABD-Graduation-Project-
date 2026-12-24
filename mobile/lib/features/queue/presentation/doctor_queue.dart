import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/home_nav_bar.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/contracts/queue_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/count_card.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/clinic_cubit.dart';
import '../data/queue_repository.dart';

/// Opens the line from the doctor's home, and says how many wait.
class QueueCard extends StatelessWidget {
  const QueueCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final queue = context.read<QueueRepository>();
    return CountCard(
      icon: Icons.airline_seat_recline_normal,
      title: l10n.queueTitle,
      path: '/doctor/queue',
      changes: queue.changes,
      count: () async => (await queue.line()).where((e) => e.status == QueueStatus.waiting).length,
      text: (count) => count == null ? l10n.queueToday : l10n.queueWaiting(count),
    );
  }
}

/// The doctor's patients today: call the next one, then finish the visit.
class DoctorQueuePage extends StatelessWidget {
  const DoctorQueuePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final queue = context.read<QueueRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.queueTitle)),
      bottomNavigationBar: const HomeNavBar(HomeTab.queue),
      body: SafeArea(
        child: LoadView<List<QueueEntryDto>>(
          load: queue.line,
          refresh: queue.changes,
          builder: (context, line, reload) => RefreshIndicator(
            onRefresh: reload,
            child: BlocProvider(create: (_) => SubmitCubit(), child: _Line(line)),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.line);

  final List<QueueEntryDto> line;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final queue = context.read<QueueRepository>();
    final submit = context.watch<SubmitCubit>().state;
    final current = line.where((e) => e.status == QueueStatus.inConsultation).firstOrNull;
    final hasWaiting = line.any((e) => e.status == QueueStatus.waiting);
    VoidCallback? act(Future<void> Function() step) => submit.busy ? null : () => context.read<SubmitCubit>().run(step);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.nowServing, style: TextStyle(color: context.nabd.muted)),
                const SizedBox(height: 4),
                Text(
                  current == null ? l10n.queueNobody : l10n.queueEntry(current.number, current.patientName.of(l10n.localeName)),
                  style: context.text.titleLarge,
                ),
                const SizedBox(height: 16),
                if (submit.failure case final failure?) ...[ErrorNote(failure), const SizedBox(height: 12)],
                if (current == null)
                  FilledButton.icon(
                    onPressed: hasWaiting ? act(queue.callNext) : null,
                    icon: const Icon(Icons.campaign_outlined),
                    label: Text(l10n.callNext),
                  )
                else ...[
                  OutlinedButton.icon(
                    onPressed: () => context.push('/doctor/patients/${current.patientId}'),
                    icon: const Icon(Icons.folder_shared_outlined),
                    label: Text(l10n.openRecord),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: act(() => queue.move(current.id, QueueStep.finish)),
                    icon: const Icon(Icons.check),
                    label: Text(l10n.finishVisit),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: act(() => queue.move(current.id, QueueStep.skip)), child: Text(l10n.notHere)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (line.isEmpty) Text(l10n.queueEmpty, style: TextStyle(color: context.nabd.muted)),
        for (final e in line)
          _EntryTile(
            e,
            // Someone who was not there can still be called once the doctor is free.
            onCall: e.status == QueueStatus.skipped && current == null ? act(() => queue.move(e.id, QueueStep.call)) : null,
          ),
      ],
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile(this.entry, {this.onCall});

  final QueueEntryDto entry;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
    final (status, color) = switch (entry.status) {
      QueueStatus.waiting => (l10n.queueStatusWaiting, context.nabd.warning),
      QueueStatus.inConsultation => (l10n.queueStatusNow, context.nabd.accent),
      QueueStatus.done => (l10n.queueStatusDone, context.nabd.success),
      QueueStatus.skipped => (l10n.queueStatusSkipped, context.nabd.muted),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () => context.push('/doctor/patients/${entry.patientId}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: context.colors.primaryContainer,
          child: Text(
            '${entry.number}',
            textScaler: TextScaler.noScaling,
            style: context.text.titleMedium!.copyWith(color: context.colors.onPrimaryContainer),
          ),
        ),
        title: Text(entry.patientName.of(l10n.localeName)),
        subtitle: Text.rich(
          TextSpan(
            text: '${clock.time(entry.startsAt)}  ',
            children: [
              TextSpan(
                text: status,
                style: context.text.labelLarge!.copyWith(color: color),
              ),
            ],
          ),
        ),
        trailing: onCall == null ? null : TextButton(onPressed: onCall, child: Text(l10n.callAgain)),
      ),
    );
  }
}
