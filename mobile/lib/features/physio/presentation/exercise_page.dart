import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/physio_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/number_field.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/physio_repository.dart';
import '../tracking/pose_source.dart';
import '../tracking/rep_counter.dart';
import 'physio_entry.dart';
import 'tracking_page.dart';

/// One prescribed exercise: how to do it, the camera guide, and the form that saves the session.
class ExercisePage extends StatelessWidget {
  const ExercisePage({super.key, required this.prescriptionId});

  final String prescriptionId;

  @override
  Widget build(BuildContext context) {
    final physio = context.read<PhysioRepository>();
    return Scaffold(
      appBar: AppBar(title: const PhysioTitle()),
      body: SafeArea(
        child: LoadView<(ExerciseDto, ExercisePrescriptionDto, Set<String>)>(
          load: () async {
            const gone = ApiFailure(FailureKind.notFound, code: 'physio.prescription_not_found');
            final plan = (await physio.prescriptions()).where((p) => p.id == prescriptionId).firstOrNull ?? (throw gone);
            final exercise = (await physio.exercises()).where((e) => e.key == plan.exerciseKey).firstOrNull ?? (throw gone);
            return (exercise, plan, {for (final s in await physio.sessions()) s.id});
          },
          builder: (context, data, _) => BlocProvider(
            create: (_) => SubmitCubit(),
            child: _Exercise(exercise: data.$1, plan: data.$2, knownSessions: data.$3),
          ),
        ),
      ),
    );
  }
}

class _Exercise extends StatefulWidget {
  const _Exercise({required this.exercise, required this.plan, required this.knownSessions});

  final ExerciseDto exercise;
  final ExercisePrescriptionDto plan;

  /// The sessions before this one, to recognise it on the server.
  final Set<String> knownSessions;

  @override
  State<_Exercise> createState() => _ExerciseState();
}

class _ExerciseState extends State<_Exercise> {
  final _form = GlobalKey<FormState>();
  late final _known = widget.knownSessions;
  late final _sets = TextEditingController(text: '${widget.plan.sets}');
  late final _reps = TextEditingController(text: '${widget.plan.sets * widget.plan.reps}');
  TrackingResult? _result;
  int? _pain;

  /// The last try may have arrived even though its answer did not.
  bool _isUnsure = false;

  @override
  void dispose() {
    _sets.dispose();
    _reps.dispose();
    super.dispose();
  }

  Future<void> _track() async {
    // A new one each time, so an abandoned try leaves no reps behind.
    final counter = RepCounter.of(widget.exercise, widget.plan)!;
    final result = await Navigator.of(context).push<TrackingResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => TrackingPage(exercise: widget.exercise, counter: counter),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _result = result;
      _sets.text = '${result.sets}';
      _reps.text = '${result.measurements.length}';
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final physio = context.read<PhysioRepository>();
    final submit = context.read<SubmitCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = L10n.of(context).physioSaved;
    final isSaved = await submit.run(() async {
      if (_isUnsure) {
        final sessions = await physio.sessions();
        if (sessions.any((s) => s.prescriptionId == widget.plan.id && !_known.contains(s.id))) return physio.refresh();
      }
      await physio.log(
        prescriptionId: widget.plan.id,
        setsDone: int.parse(_sets.text),
        repsDone: int.parse(_reps.text),
        painLevel: _pain!,
        engine: _result?.engine ?? TrackingEngine.manual,
        measurements: _result?.measurements ?? const [],
      );
    });
    if (!mounted) return;
    if (!isSaved) {
      _isUnsure = true;
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(saved)));
    context.go('/patient/physio');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final (exercise, plan) = (widget.exercise, widget.plan);
    final counter = context.read<PoseSources>().isAvailable ? RepCounter.of(exercise, plan) : null;
    final muted = context.text.bodySmall!.copyWith(color: context.nabd.muted);
    const gap = SizedBox(height: 16);
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(exercise.name.of(l10n.localeName), style: context.text.headlineSmall),
          Text(l10n.physioPlan(plan.sets, plan.reps), style: TextStyle(color: context.nabd.accent)),
          const SizedBox(height: 8),
          Text(exercise.instructions.of(l10n.localeName)),
          gap,
          if (counter == null)
            Text(l10n.physioNoCamera, style: muted)
          else ...[
            Text(counter.joint.isSeenFromTheFront ? l10n.physioFacing : l10n.physioSideOn),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: _track, icon: const Icon(Icons.videocam_outlined), label: Text(l10n.physioStart)),
            const SizedBox(height: 8),
            Text(l10n.physioPrivacy, style: muted),
          ],
          const SizedBox(height: 4),
          Text(l10n.physioSafety, style: muted),
          const Divider(height: 40),
          Text(l10n.physioLog, style: context.text.titleMedium),
          const SizedBox(height: 12),
          if (_result case final result?) ...[
            Note(l10n.cameraResult(result.measurements.length, result.goodReps)),
            TextButton(onPressed: () => setState(() => _result = null), child: Text(l10n.removeCameraResult)),
          ],
          NumberField(label: l10n.setsDone, controller: _sets, min: 1, max: 50),
          gap,
          NumberField(label: l10n.repsDone, controller: _reps, min: 0, max: 5000),
          gap,
          Text(l10n.painQuestion),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var n = 0; n <= 10; n++)
                ChoiceChip(label: Text('$n'), selected: _pain == n, onSelected: (_) => setState(() => _pain = n)),
            ],
          ),
          if ((_pain ?? 0) >= 7) ...[const SizedBox(height: 12), Note(l10n.painStrong, isError: true)],
          gap,
          // Pain has no default, so nobody reports "no pain" by accident.
          SubmitButton(label: l10n.physioSave, onPressed: _pain == null ? null : _save),
        ],
      ),
    );
  }
}
