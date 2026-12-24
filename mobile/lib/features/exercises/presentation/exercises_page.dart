import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feature_tile.dart';
import '../../../core/widgets/forms.dart';
import '../data/exercise_library.dart';
import 'camera_stage.dart';
import 'session_panel.dart';

IconData _iconOf(BodyArea area) => switch (area) {
  BodyArea.knee => Icons.directions_walk,
  BodyArea.shoulder => Icons.sports_gymnastics,
  BodyArea.lowerBack => Icons.airline_seat_recline_normal,
  BodyArea.neck => Icons.face_outlined,
  BodyArea.posture => Icons.accessibility_new,
};

/// Your Exercises: a camera workspace open to every patient. Exercises from a therapist stay on their own page, with a booking.
class ExercisesPage extends StatefulWidget {
  const ExercisesPage({super.key});

  @override
  State<ExercisesPage> createState() => _ExercisesPageState();
}

class _ExercisesPageState extends State<ExercisesPage> {
  final _session = GlobalKey();
  BodyArea? _area;
  LibraryExercise? _chosen;

  void _choose(LibraryExercise exercise) {
    setState(() => _chosen = exercise);
    // Up to the timer and counter, which are above the cards.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_session.currentContext case final context?) {
        Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final chosen = _chosen;
    return Scaffold(
      appBar: AppBar(title: FitTitle(l10n.yourExercises)),
      body: SafeArea(
        child: PageColumn(
          children: [
            Note(l10n.exerciseSafety),
            CameraStage(area: chosen?.area),
            Card(
              key: _session,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: chosen == null
                    ? Text(l10n.chooseExerciseFirst, textAlign: TextAlign.center, style: context.text.titleMedium)
                    : SessionPanel(chosen, key: ValueKey(chosen.key)),
              ),
            ),
            Semantics(header: true, child: Text(l10n.chooseExercises, style: context.text.headlineSmall)),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final area in [null, ...BodyArea.values])
                  ChoiceChip(
                    label: Text(area?.label(l10n) ?? l10n.filterAll),
                    selected: _area == area,
                    onSelected: (_) => setState(() => _area = area),
                  ),
              ],
            ),
            TileGrid(
              minWidth: 260,
              maxColumns: 2,
              children: [
                for (final e in exerciseLibrary)
                  if (_area == null || e.area == _area) _ExerciseCard(e, isSelected: e == chosen, onTap: () => _choose(e)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard(this.exercise, {required this.isSelected, required this.onTap});

  final LibraryExercise exercise;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final e = exercise;
    final color = isSelected ? context.colors.onPrimaryContainer : context.colors.onSurface;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? context.colors.primaryContainer : context.colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: isSelected ? context.nabd.accent : context.colors.outline, width: isSelected ? 2 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: color),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: context.colors.primary,
                        foregroundColor: context.colors.onPrimary,
                        child: Icon(_iconOf(e.area), size: 28),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.name.of(l10n.localeName), style: context.text.titleMedium!.copyWith(color: color)),
                            Text(e.area.label(l10n)),
                          ],
                        ),
                      ),
                      if (isSelected) Icon(Icons.check_circle, color: color, semanticLabel: l10n.selectedLabel),
                    ],
                  ),
                  Text(
                    [
                      l10n.exerciseAmount(e.sets, e.reps),
                      if (e.holdSeconds case final s?) l10n.exerciseHold(s),
                      l10n.exerciseMinutes(e.minutes),
                    ].join(' · '),
                    style: context.text.labelLarge!.copyWith(color: color),
                  ),
                  for (final cue in e.cues) Text('• ${cue.of(l10n.localeName)}'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
