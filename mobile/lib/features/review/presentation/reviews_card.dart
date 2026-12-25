import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/widgets/count_card.dart';
import '../data/review_repository.dart';

/// Opens the AI review inbox, and says how many items wait.
class ReviewsCard extends StatelessWidget {
  const ReviewsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final reviews = context.read<ReviewRepository>();
    return CountCard(
      icon: Icons.rate_review_outlined,
      title: l10n.reviewsTitle,
      path: '/doctor/reviews',
      changes: reviews.changes,
      count: () async => (await reviews.list(ConversationStatus.pendingDoctorReview)).length,
      text: (count) => count == null ? l10n.reviewsCard : l10n.reviewsWaiting(count),
    );
  }
}
