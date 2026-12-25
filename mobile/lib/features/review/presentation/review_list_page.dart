import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../app/home_nav_bar.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/status_badge.dart';
import '../../clinic/clinic_cubit.dart';
import '../data/review_repository.dart';
import 'review_parts.dart';

/// The doctor's inbox. It opens on what waits for a decision.
class ReviewListPage extends StatefulWidget {
  const ReviewListPage({super.key});

  @override
  State<ReviewListPage> createState() => _ReviewListPageState();
}

class _ReviewListPageState extends State<ReviewListPage> {
  /// Null shows every status.
  ConversationStatus? _status = ConversationStatus.pendingDoctorReview;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final reviews = context.read<ReviewRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reviewsTitle)),
      bottomNavigationBar: const HomeNavBar(HomeTab.reviews),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                spacing: 8,
                children: [
                  for (final status in [
                    ConversationStatus.pendingDoctorReview,
                    null,
                    ...ConversationStatus.values.where((s) => s != ConversationStatus.pendingDoctorReview),
                  ])
                    ChoiceChip(
                      label: Text(status == null ? l10n.filterAll : statusLabel(l10n, status)),
                      selected: _status == status,
                      onSelected: (_) => setState(() => _status = status),
                    ),
                ],
              ),
            ),
            Expanded(
              child: LoadView<List<ReviewDto>>(
                key: ValueKey(_status),
                load: () => reviews.list(_status),
                refresh: reviews.changes,
                builder: (context, items, reload) => RefreshIndicator(
                  onRefresh: reload,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: items.isEmpty ? 1 : items.length,
                    itemBuilder: (context, i) => items.isEmpty
                        ? Text(
                            _status == ConversationStatus.inProgress ? l10n.reviewsInProgress : l10n.reviewsEmpty,
                            style: TextStyle(color: context.nabd.muted),
                          )
                        : _ReviewTile(items[i]),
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

class _ReviewTile extends StatelessWidget {
  const _ReviewTile(this.review);

  final ReviewDto review;

  @override
  Widget build(BuildContext context) {
    final language = L10n.of(context).localeName;
    final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/doctor/reviews/${review.conversationId}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(review.patientName.of(language), style: context.text.titleMedium),
              Text(
                joinFacts([review.specialtyName.of(language), clock.day(review.endedAt, language), clock.time(review.endedAt)]),
                style: context.text.bodySmall!.copyWith(color: context.nabd.muted),
              ),
              const SizedBox(height: 8),
              ReviewBadges(review),
            ],
          ),
        ),
      ),
    );
  }
}
