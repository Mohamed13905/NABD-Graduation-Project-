import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/auto_text.dart';
import '../../clinic/clinic_cubit.dart';

/// Who, where and when, on the clinic's clock.
class VisitCard extends StatelessWidget {
  const VisitCard(this.visit, {super.key, this.children = const []});

  final AppointmentDto visit;

  /// More lines or buttons below.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
    final (status, color) = switch (visit.status) {
      AppointmentStatus.held => (l10n.waitingPayment, context.nabd.warning),
      AppointmentStatus.confirmed => (l10n.statusAppointmentConfirmed, context.nabd.success),
      AppointmentStatus.completed => (l10n.visitCompleted, context.nabd.success),
      AppointmentStatus.noShow => (l10n.visitNoShow, context.nabd.warning),
      AppointmentStatus.cancelled => (l10n.visitCancelled, context.colors.error),
      AppointmentStatus.expired => (l10n.visitExpired, context.nabd.muted),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(visit.doctorName.of(language), style: context.text.titleMedium),
            const SizedBox(height: 4),
            Text(joinFacts([clock.day(visit.startsAt, language), clock.time(visit.startsAt)])),
            Text(visit.branchName.of(language), style: TextStyle(color: context.nabd.muted)),
            const SizedBox(height: 4),
            Text(status, style: context.text.labelLarge!.copyWith(color: color)),
            if (visit.holdExpiresAt case final until? when visit.status == AppointmentStatus.held)
              Text(l10n.heldUntil(clock.time(until)), style: context.text.bodySmall),
            ...children,
          ],
        ),
      ),
    );
  }
}
