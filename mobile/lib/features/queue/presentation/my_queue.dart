import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/contracts/queue_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/live_value.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/queue_repository.dart';

/// The patient's place in today's line, live.
class MyQueuePage extends StatelessWidget {
  const MyQueuePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final queue = context.read<QueueRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.queueTitle)),
      body: SafeArea(
        // A record, because null means "no ticket" here.
        child: LoadView<(MyTicketDto?,)>(
          load: () async => (await queue.mine(),),
          refresh: queue.changes,
          builder: (context, data, reload) => RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: switch (data.$1) {
                null => [
                  Icon(Icons.groups_outlined, size: 56, color: context.nabd.accent),
                  const SizedBox(height: 16),
                  Text(l10n.queueNone, textAlign: TextAlign.center, style: context.text.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    l10n.queueHow,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.nabd.muted),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: () => context.go('/patient/appointments'), child: Text(l10n.appointmentsTitle)),
                ],
                final ticket => [
                  Semantics(liveRegion: true, child: _Place(ticket)),
                  const SizedBox(height: 16),
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      title: Text(l10n.nowServing),
                      subtitle: Text(ticket.doctorName.of(l10n.localeName)),
                      trailing: Text(
                        ticket.servingNumber == null ? '—' : '#${ticket.servingNumber}',
                        textDirection: TextDirection.ltr,
                        style: context.text.headlineSmall!.copyWith(color: context.nabd.accent),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.queueLive,
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall!.copyWith(color: context.nabd.muted),
                  ),
                ],
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Place extends StatelessWidget {
  const _Place(this.ticket);

  final MyTicketDto ticket;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    if (ticket.status == QueueStatus.waiting) {
      final color = context.colors.onPrimary;
      return Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(gradient: context.brandGradient, borderRadius: BorderRadius.circular(24)),
        child: Column(
          children: [
            Text(l10n.yourTicket, style: context.text.titleMedium!.copyWith(color: color)),
            Text(
              '#${ticket.number}',
              textDirection: TextDirection.ltr,
              style: context.text.displayLarge!.copyWith(color: color),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.queueAhead(ticket.ahead),
              textAlign: TextAlign.center,
              style: context.text.titleMedium!.copyWith(color: color),
            ),
          ],
        ),
      );
    }
    final (icon, color, text) = switch (ticket.status) {
      QueueStatus.inConsultation => (Icons.notifications_active_outlined, context.nabd.success, l10n.queueYourTurn),
      QueueStatus.skipped => (Icons.person_off_outlined, context.nabd.warning, l10n.queueSkipped),
      _ => (Icons.check_circle_outline, context.nabd.success, l10n.queueDone),
    };
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
      ),
      child: Column(
        spacing: 12,
        children: [
          Icon(icon, size: 56, color: color),
          Text(text, textAlign: TextAlign.center, style: context.text.titleLarge),
        ],
      ),
    );
  }
}

/// The patient's place while they are in the line. Otherwise it shows nothing.
class MyTicketCard extends StatelessWidget {
  const MyTicketCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final queue = context.read<QueueRepository>();
    return LiveValue<MyTicketDto>(
      load: queue.mine,
      changes: queue.changes,
      builder: (context, ticket) {
        if (ticket == null || ticket.status == QueueStatus.done) return const SizedBox.shrink();
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          clipBehavior: Clip.antiAlias,
          color: context.colors.primaryContainer,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            textColor: context.colors.onPrimaryContainer,
            iconColor: context.colors.onPrimaryContainer,
            onTap: () => context.go('/patient/queue'),
            leading: const Icon(Icons.groups_outlined),
            title: Text(l10n.queueCardTitle(ticket.number)),
            subtitle: Text(switch (ticket.status) {
              QueueStatus.inConsultation => l10n.queueYourTurn,
              QueueStatus.skipped => l10n.queueSkipped,
              _ => l10n.queueAhead(ticket.ahead),
            }),
            trailing: const Icon(Icons.chevron_right),
          ),
        );
      },
    );
  }
}

/// For a visit today. The server decides whether it is time, because the phone's clock may be wrong.
class CheckInButton extends StatelessWidget {
  const CheckInButton(this.visit, {super.key});

  final AppointmentDto visit;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => SubmitCubit(),
    child: Builder(
      builder: (context) => SubmitButton(
        label: L10n.of(context).checkIn,
        onPressed: () async {
          final queue = context.read<QueueRepository>();
          if (await context.read<SubmitCubit>().run(() => queue.checkIn(visit.id)) && context.mounted) context.go('/patient/queue');
        },
      ),
    ),
  );
}
