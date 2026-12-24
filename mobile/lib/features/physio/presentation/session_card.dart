import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/physio_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/auto_text.dart';

/// One finished session, for the patient's history and the therapist's list.
class SessionCard extends StatelessWidget {
  const SessionCard(this.session, {super.key, required this.title, required this.isTherapist, this.child});

  final PhysioSessionDto session;
  final String title;
  final bool isTherapist;

  /// The therapist's review form.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final s = session;
    final isReviewed = s.confirmedAt != null;
    final muted = context.text.bodySmall!.copyWith(color: context.nabd.muted);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Text(title, style: context.text.titleMedium),
            Text(
              isReviewed ? (isTherapist ? l10n.physioReviewedShort : l10n.physioReviewed) : l10n.physioAwaiting,
              style: context.text.labelLarge!.copyWith(color: isReviewed ? context.nabd.success : context.nabd.warning),
            ),
            Text(DateFormat('EEEE d MMMM', l10n.localeName).format(s.completedAt.toLocal()), style: muted),
            Text(l10n.physioDone(s.setsDone, s.repsDone, s.painLevel)),
            if (s.formScore case final score?)
              Text(l10n.physioForm(score))
            else if (s.engine == TrackingEngine.manual)
              Text(l10n.byHand, style: muted),
            if (s.doctorComment case final comment? when comment.isNotEmpty) ...[const Divider(height: 20), AutoText(comment)],
            ?child,
          ],
        ),
      ),
    );
  }
}
