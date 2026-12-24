import 'package:material_ui/material_ui.dart';

import '../contracts/enums.dart';
import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';

/// One label per status, for patients and doctors alike.
String statusLabel(L10n l10n, ConversationStatus status) => switch (status) {
  ConversationStatus.inProgress => l10n.statusInProgress,
  ConversationStatus.pendingDoctorReview => l10n.statusPending,
  ConversationStatus.confirmed => l10n.statusConfirmed,
  ConversationStatus.edited => l10n.statusEdited,
  ConversationStatus.appointmentRequired => l10n.statusRequired,
  ConversationStatus.appointmentPending => l10n.statusAppointmentPending,
  ConversationStatus.appointmentConfirmed => l10n.statusAppointmentConfirmed,
};

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});

  final ConversationStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      ConversationStatus.inProgress || ConversationStatus.appointmentPending => context.nabd.accent,
      ConversationStatus.pendingDoctorReview || ConversationStatus.appointmentRequired => context.nabd.warning,
      ConversationStatus.confirmed || ConversationStatus.edited || ConversationStatus.appointmentConfirmed => context.nabd.success,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(statusLabel(L10n.of(context), status), style: context.text.labelMedium),
    );
  }
}
