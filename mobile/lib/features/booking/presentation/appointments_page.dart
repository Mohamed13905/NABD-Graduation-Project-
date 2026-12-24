import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../app/home_nav_bar.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../physio/data/physio_repository.dart';
import '../../physio/presentation/physio_entry.dart';
import '../../clinic/clinic_cubit.dart';
import '../../queue/presentation/my_queue.dart';
import '../data/booking_repository.dart';
import 'slot_picker.dart';
import 'visit_card.dart';

/// The reservation waiting for payment, then upcoming and past visits.
class AppointmentsPage extends StatelessWidget {
  const AppointmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final booking = context.read<BookingRepository>();
    final physio = context.read<PhysioRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appointmentsTitle)),
      bottomNavigationBar: const HomeNavBar(HomeTab.visits),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/patient/book'),
        icon: const Icon(Icons.add),
        label: Text(l10n.bookTitle),
      ),
      body: SafeArea(
        child: LoadView<List<AppointmentDto>>(
          load: () async {
            // A payment confirmed a moment ago can open Smart Physical Therapy, and a cancelled visit can close it.
            final access = physio.refreshAccess();
            final visits = await booking.mine();
            await access;
            return visits;
          },
          refresh: booking.changes,
          builder: (context, all, reload) {
            final now = DateTime.now();
            final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
            // Someone who comes late can still check in, so a visit of today stays here until the doctor finishes it.
            bool isToday(AppointmentDto a) => clock.dayKey(a.startsAt) == clock.dayKey(now);
            final held = [...all.where((a) => a.status == AppointmentStatus.held)];
            final next = [...all.where((a) => a.status == AppointmentStatus.confirmed && (a.startsAt.isAfter(now) || isToday(a)))];
            final past = [...all.where((a) => !held.contains(a) && !next.contains(a))].reversed;
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  const MyTicketCard(),
                  const PhysioEntry(),
                  if (all.isEmpty) Text(l10n.noAppointments, style: TextStyle(color: context.nabd.muted)),
                  for (final a in held)
                    VisitCard(
                      a,
                      children: [
                        const SizedBox(height: 12),
                        FilledButton(onPressed: () => context.go('/patient/appointments/pay/${a.id}'), child: Text(l10n.completePayment)),
                        const SizedBox(height: 4),
                        _CancelButton(a),
                      ],
                    ),
                  if (next.isNotEmpty) _Heading(l10n.upcoming),
                  for (final a in next)
                    VisitCard(
                      a,
                      children: [
                        const SizedBox(height: 12),
                        if (isToday(a)) ...[CheckInButton(a), const SizedBox(height: 8)],
                        if (a.startsAt.isAfter(now)) ...[
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => BlocProvider(create: (_) => SubmitCubit(), child: _MovePage(a)),
                              ),
                            ),
                            child: Text(l10n.reschedule),
                          ),
                          const SizedBox(height: 4),
                          _CancelButton(a),
                        ],
                      ],
                    ),
                  if (past.isNotEmpty) _Heading(l10n.past),
                  for (final a in past) VisitCard(a),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(text, style: context.text.titleMedium),
  );
}

class _CancelButton extends StatelessWidget {
  const _CancelButton(this.visit);

  final AppointmentDto visit;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(foregroundColor: context.colors.error),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => BlocProvider(create: (_) => SubmitCubit(), child: _CancelDialog(visit)),
    ),
    child: Text(L10n.of(context).cancelAppointment),
  );
}

class _CancelDialog extends StatelessWidget {
  const _CancelDialog(this.visit);

  final AppointmentDto visit;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final submit = context.watch<SubmitCubit>().state;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.cancelQuestion),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.cancelBody),
          if (submit.failure case final failure?) ...[const SizedBox(height: 12), ErrorNote(failure)],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.keepIt)),
        FilledButton(
          onPressed: submit.busy
              ? null
              : () async {
                  final booking = context.read<BookingRepository>();
                  if (await context.read<SubmitCubit>().run(() => booking.cancel(visit.id)) && context.mounted) Navigator.pop(context);
                },
          child: Text(l10n.cancelAppointment),
        ),
      ],
    );
  }
}

/// Another time with the same doctor at the same branch. What was paid stays valid.
class _MovePage extends StatefulWidget {
  const _MovePage(this.visit);

  final AppointmentDto visit;

  @override
  State<_MovePage> createState() => _MovePageState();
}

class _MovePageState extends State<_MovePage> {
  DateTime? _startsAt;
  final _retry = ValueNotifier(0);

  @override
  void dispose() {
    _retry.dispose();
    super.dispose();
  }

  Future<void> _move() async {
    final booking = context.read<BookingRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final text = L10n.of(context).moved;
    final moved = await context.read<SubmitCubit>().run(() => booking.move(widget.visit, _startsAt!));
    if (!mounted) return;
    if (!moved) {
      setState(() => _startsAt = null);
      _retry.value++;
      return;
    }
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reschedule)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            VisitCard(widget.visit),
            SlotPicker(
              doctorId: widget.visit.doctorId,
              branchId: widget.visit.branchId,
              selected: _startsAt,
              onChanged: (at) => setState(() => _startsAt = at),
              refresh: _retry,
            ),
            const SizedBox(height: 16),
            SubmitButton(label: l10n.moveHere, onPressed: _startsAt == null ? null : _move),
          ],
        ),
      ),
    );
  }
}
