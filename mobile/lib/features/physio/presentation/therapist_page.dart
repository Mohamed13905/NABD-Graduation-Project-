import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/physio_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/number_field.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/physio_repository.dart';
import 'physio_entry.dart';
import 'session_card.dart';

/// The therapist's side: sessions to review, and the exercises prescribed so far.
class TherapistPage extends StatelessWidget {
  const TherapistPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    final physio = context.read<PhysioRepository>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const PhysioTitle(),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.tabSessions),
              Tab(text: l10n.tabExercises),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.go('/doctor/physio/prescribe'),
          icon: const Icon(Icons.add),
          label: Text(l10n.prescribe),
        ),
        body: SafeArea(
          child: LoadView<(List<ExerciseDto>, List<ExercisePrescriptionDto>, List<PhysioSessionDto>, List<PatientItemDto>)>(
            load: () async => (await physio.exercises(), await physio.prescriptions(), await physio.sessions(), await physio.patients()),
            refresh: physio.changes,
            builder: (context, data, reload) {
              final (exercises, plans, sessions, patients) = data;
              final exerciseNames = {for (final e in exercises) e.key: e.name.of(language)};
              final patientNames = {for (final p in patients) p.id: p.name.of(language)};
              String title(String patientId, String key) => joinFacts([?patientNames[patientId], exerciseNames[key] ?? key]);
              Widget list(String empty, List<Widget> children) => RefreshIndicator(
                onRefresh: reload,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: children.isEmpty ? [Text(empty, style: TextStyle(color: context.nabd.muted))] : children,
                ),
              );
              // Those that wait come first. Each group stays newest first.
              final ordered = [...sessions.where((s) => s.confirmedAt == null), ...sessions.where((s) => s.confirmedAt != null)];
              return TabBarView(
                children: [
                  list(l10n.physioNoSessions, [
                    for (final s in ordered)
                      SessionCard(
                        s,
                        key: ValueKey(s.id),
                        title: title(s.patientId, s.exerciseKey),
                        isTherapist: true,
                        child: s.confirmedAt == null ? BlocProvider(create: (_) => SubmitCubit(), child: _Review(s.id)) : null,
                      ),
                  ]),
                  list(l10n.noPrescriptions, [
                    for (final p in plans)
                      Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(title: Text(title(p.patientId, p.exerciseKey)), subtitle: Text(l10n.physioPlan(p.sets, p.reps))),
                      ),
                  ]),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Review extends StatefulWidget {
  const _Review(this.sessionId);

  final String sessionId;

  @override
  State<_Review> createState() => _ReviewState();
}

class _ReviewState extends State<_Review> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final physio = context.read<PhysioRepository>();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          ListenableBuilder(
            listenable: _comment,
            builder: (context, _) => TextField(
              controller: _comment,
              textDirection: directionOf(_comment.text),
              minLines: 1,
              maxLines: 4,
              maxLength: 1000,
              decoration: InputDecoration(labelText: l10n.commentOptional, counterText: ''),
            ),
          ),
          SubmitButton(
            label: l10n.confirmReviewed,
            onPressed: () => context.read<SubmitCubit>().run(() => physio.confirm(widget.sessionId, _comment.text)),
          ),
        ],
      ),
    );
  }
}

class PrescribePage extends StatelessWidget {
  const PrescribePage({super.key});

  @override
  Widget build(BuildContext context) {
    final physio = context.read<PhysioRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(L10n.of(context).prescribe, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: LoadView<(List<ExerciseDto>, List<PatientItemDto>)>(
          load: () async => (await physio.exercises(), await physio.patients()),
          builder: (context, data, _) => BlocProvider(
            create: (_) => SubmitCubit(),
            child: _PrescribeForm(exercises: data.$1, patients: data.$2),
          ),
        ),
      ),
    );
  }
}

class _PrescribeForm extends StatefulWidget {
  const _PrescribeForm({required this.exercises, required this.patients});

  final List<ExerciseDto> exercises;
  final List<PatientItemDto> patients;

  @override
  State<_PrescribeForm> createState() => _PrescribeFormState();
}

class _PrescribeFormState extends State<_PrescribeForm> {
  final _form = GlobalKey<FormState>();
  final _sets = TextEditingController(text: '3');
  final _reps = TextEditingController(text: '10');
  PatientItemDto? _patient;
  ExerciseDto? _exercise;

  @override
  void dispose() {
    _sets.dispose();
    _reps.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final physio = context.read<PhysioRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final done = L10n.of(context).prescribed;
    final isSaved = await context.read<SubmitCubit>().run(
      () =>
          physio.prescribe(patientId: _patient!.id, exerciseKey: _exercise!.key, sets: int.parse(_sets.text), reps: int.parse(_reps.text)),
    );
    if (!mounted || !isSaved) return;
    messenger.showSnackBar(SnackBar(content: Text(done)));
    context.go('/doctor/physio');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    const gap = SizedBox(height: 16);
    if (widget.patients.isEmpty) return Center(child: Text(l10n.noPatients));
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppDropdown<PatientItemDto>(
            label: l10n.patientLabel,
            value: _patient,
            items: widget.patients,
            itemLabel: (p) => p.name.of(language),
            onChanged: (p) => setState(() => _patient = p),
          ),
          gap,
          AppDropdown<ExerciseDto>(
            label: l10n.exerciseLabel,
            value: _exercise,
            items: widget.exercises,
            itemLabel: (e) => e.name.of(language),
            onChanged: (e) => setState(() => _exercise = e),
          ),
          if (_exercise case final exercise?) ...[
            const SizedBox(height: 8),
            Text(exercise.instructions.of(language), style: TextStyle(color: context.nabd.muted)),
          ],
          gap,
          NumberField(label: l10n.sets, controller: _sets, min: 1, max: 20),
          gap,
          NumberField(label: l10n.reps, controller: _reps, min: 1, max: 100),
          const SizedBox(height: 8),
          Text(l10n.prescribeRule, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
          gap,
          SubmitButton(label: l10n.prescribeAction, onPressed: _patient == null || _exercise == null ? null : _save),
        ],
      ),
    );
  }
}
