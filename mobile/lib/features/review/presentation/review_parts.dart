import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/status_badge.dart';

/// The status, and the urgency when it is more than routine.
class ReviewBadges extends StatelessWidget {
  const ReviewBadges(this.review, {super.key});

  final ReviewDto review;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final urgent = switch (review.urgency) {
      Urgency.routine => null,
      Urgency.urgent => (l10n.urgencyUrgent, context.nabd.warning),
      Urgency.emergency => (l10n.urgencyEmergency, context.colors.error),
    };
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (urgent case (final label, final color))
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: color),
              const SizedBox(width: 4),
              Text(label, style: context.text.labelMedium!.copyWith(color: color)),
            ],
          ),
        StatusBadge(review.status),
      ],
    );
  }
}

/// A titled card. It is left out when there is nothing in it.
class ReviewSection extends StatelessWidget {
  const ReviewSection(this.title, this.lines, {super.key, this.color});

  final String title;
  final List<String> lines;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: context.text.titleSmall!.copyWith(color: color ?? context.nabd.accent)),
            for (final line in lines) ...[const SizedBox(height: 6), AutoText(line)],
          ],
        ),
      ),
    );
  }
}
