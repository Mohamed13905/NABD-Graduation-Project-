import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/chat_bubble.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/clinic_cubit.dart';
import '../data/review_repository.dart';
import 'decision_page.dart';
import 'review_cubit.dart';
import 'review_parts.dart';

/// One item: the AI's summary, the whole transcript, and the three decisions while it waits.
class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) =>
      BlocProvider(create: (context) => ReviewCubit(context.read<ReviewRepository>(), id), child: const _Review());
}

class _Review extends StatefulWidget {
  const _Review();

  @override
  State<_Review> createState() => _ReviewState();
}

class _ReviewState extends State<_Review> {
  late final _changes = context.read<ReviewRepository>().changes;

  @override
  void initState() {
    super.initState();
    _changes.addListener(_onChange);
  }

  @override
  void dispose() {
    _changes.removeListener(_onChange);
    super.dispose();
  }

  /// Not while the doctor writes a decision: that must be about the version they saw.
  void _onChange() {
    if (ModalRoute.of(context)?.isCurrent ?? false) context.read<ReviewCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final cubit = context.read<ReviewCubit>();
    final (:review, :failure) = context.watch<ReviewCubit>().state;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(review?.patientName.of(l10n.localeName) ?? l10n.reviewsTitle, overflow: TextOverflow.ellipsis),
          actions: [
            if (review != null)
              IconButton(
                tooltip: l10n.openRecord,
                onPressed: () => context.push('/doctor/patients/${review.patientId}'),
                icon: const Icon(Icons.folder_shared_outlined),
              ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.tabSummary),
              Tab(text: l10n.tabTranscript),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (failure != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ErrorNote(failure),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: cubit.load, child: Text(l10n.retry)),
                    ],
                  ),
                ),
              Expanded(
                child: review == null
                    ? Center(child: failure == null ? const CircularProgressIndicator() : null)
                    : TabBarView(
                        children: [
                          for (final tab in [_Summary(review), _Transcript(review)])
                            RefreshIndicator(
                              onRefresh: cubit.load,
                              child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.all(16),
                                child: tab,
                              ),
                            ),
                        ],
                      ),
              ),
              if (review?.status == ConversationStatus.pendingDoctorReview) _Actions(review!),
            ],
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.review);

  final ReviewDto review;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final r = review;
    final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
    String at(DateTime utc) => joinFacts([clock.day(utc, l10n.localeName), clock.time(utc)]);
    List<String> one(String? text) => [if (text != null && text.isNotEmpty) text];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(joinFacts([r.specialtyName.of(l10n.localeName), at(r.endedAt)]), style: TextStyle(color: context.nabd.muted)),
        const SizedBox(height: 8),
        ReviewBadges(r),
        const SizedBox(height: 12),
        if (r.isEmergency) ...[_Emergency(r), const SizedBox(height: 12)],
        ReviewSection(l10n.warningSigns, r.warningSigns, color: context.colors.error),
        if (r.decision case final decision?) ...[
          ReviewSection(l10n.doctorDecision, [
            switch (decision.action) {
              ReviewAction.confirm => l10n.decidedConfirm,
              ReviewAction.edit => l10n.decidedEdit,
              ReviewAction.requestAppointment => l10n.decidedAppointment,
            },
            joinFacts([
              decision.doctorId == context.read<SessionManager>().user.value?.doctorId ? l10n.decidedByYou : l10n.decidedByOther,
              at(decision.at),
            ]),
          ]),
          ReviewSection(l10n.reasonStaffOnly, one(decision.reason)),
        ],
        ReviewSection(l10n.editedResponse, one(r.editedResponse)),
        Note(r.hasAiSummary ? l10n.aiWritten : l10n.summaryMissing),
        const SizedBox(height: 12),
        ReviewSection(l10n.aiSummary, one(r.summary)),
        ReviewSection(l10n.aiAssessment, one(r.assessment)),
        ReviewSection(l10n.symptoms, r.symptoms),
        ReviewSection(l10n.medicalHistory, r.medicalHistory),
        ReviewSection(l10n.patientAnswers, r.answers),
        ReviewSection(l10n.measurements, r.measurements),
        ReviewSection(l10n.recommendations, r.recommendations),
        ReviewSection(l10n.aiResponse, one(r.aiResponse)),
        ReviewSection(l10n.sources, [for (final s in r.sources) '${s.fileName}: ${s.excerpt}']),
      ],
    );
  }
}

/// Tells the clinic that someone has seen the emergency, which stops the second alert to the admins.
class _Emergency extends StatelessWidget {
  const _Emergency(this.review);

  final ReviewDto review;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    if (review.acknowledgedAt != null) return Note(l10n.acknowledged);
    return BlocProvider(
      create: (_) => SubmitCubit(),
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Note(l10n.emergencyWaiting, isError: true),
            const SizedBox(height: 8),
            SubmitButton(
              label: l10n.acknowledge,
              onPressed: () => context.read<SubmitCubit>().run(context.read<ReviewCubit>().acknowledge),
            ),
          ],
        ),
      ),
    );
  }
}

/// Everything both sides wrote, including the assessment the patient never sees.
class _Transcript extends StatelessWidget {
  const _Transcript(this.review);

  final ReviewDto review;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in review.messages)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ChatBubble.of(
              m,
              isMine: m.role != MessageRole.patient,
              label: joinFacts([
                m.role == MessageRole.patient ? l10n.patient : l10n.triageTitle,
                clock.time(m.sentAt),
                if (m.kind == MessageKind.assessment) l10n.hiddenFromPatient,
              ]),
            ),
          ),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions(this.review);

  final ReviewDto review;

  Future<void> _open(BuildContext context, ReviewAction action) async {
    final cubit = context.read<ReviewCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final text = L10n.of(context).decisionSent;
    final sent = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: cubit),
            BlocProvider(create: (_) => SubmitCubit()),
          ],
          child: DecisionPage(action),
        ),
      ),
    );
    if (sent ?? false) messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Material(
      color: context.colors.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              onPressed: review.aiResponse == null ? null : () => _open(context, ReviewAction.confirm),
              child: Text(l10n.actionConfirm, textAlign: TextAlign.center),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton(onPressed: () => _open(context, ReviewAction.edit), child: Text(l10n.actionEdit)),
                OutlinedButton(
                  onPressed: () => _open(context, ReviewAction.requestAppointment),
                  child: Text(l10n.actionAppointment, textAlign: TextAlign.center),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
