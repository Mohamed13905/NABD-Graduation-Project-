import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/physio_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/load_view.dart';
import '../data/physio_repository.dart';
import 'physio_entry.dart';
import 'session_card.dart';

/// The patient's prescribed exercises, and what they did so far.
class PatientPhysioPage extends StatelessWidget {
  const PatientPhysioPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    final physio = context.read<PhysioRepository>();
    final muted = TextStyle(color: context.nabd.muted);
    return Scaffold(
      appBar: AppBar(title: const PhysioTitle()),
      body: SafeArea(
        child: LoadView<(List<ExerciseDto>, List<ExercisePrescriptionDto>, List<PhysioSessionDto>)>(
          load: () async => (await physio.exercises(), await physio.prescriptions(), await physio.sessions()),
          refresh: physio.changes,
          builder: (context, data, reload) {
            final (exercises, plan, sessions) = data;
            final names = {for (final e in exercises) e.key: e.name.of(language)};
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text(l10n.physioExercises, style: context.text.titleMedium),
                  const SizedBox(height: 8),
                  if (plan.isEmpty) Text(l10n.physioNoExercises, style: muted),
                  for (final p in plan)
                    Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => context.go('/patient/physio/${p.id}'),
                        leading: Icon(Icons.fitness_center, color: context.nabd.accent),
                        title: Text(names[p.exerciseKey] ?? p.exerciseKey),
                        subtitle: Text('${l10n.physioPlan(p.sets, p.reps)}\n${p.doctorName.of(language)}'),
                        trailing: Icon(Icons.chevron_right, color: context.nabd.accent),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(l10n.physioHistory, style: context.text.titleMedium),
                  const SizedBox(height: 8),
                  if (sessions.isEmpty) Text(l10n.physioNoSessions, style: muted),
                  for (final s in sessions) SessionCard(s, title: names[s.exerciseKey] ?? s.exerciseKey, isTherapist: false),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
