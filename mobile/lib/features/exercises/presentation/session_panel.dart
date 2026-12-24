import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/voice/voice_service.dart' show clockText;
import '../../../core/widgets/forms.dart';
import '../data/exercise_library.dart';

/// The chosen exercise with its cues, a timer and a rep counter. Give it a new key for another exercise.
class SessionPanel extends StatefulWidget {
  const SessionPanel(this.exercise, {super.key});

  final LibraryExercise exercise;

  @override
  State<SessionPanel> createState() => _SessionPanelState();
}

class _SessionPanelState extends State<SessionPanel> {
  final _clock = Stopwatch();
  Timer? _ticker;

  /// Of all sets together.
  int _reps = 0;

  int get _allReps => widget.exercise.sets * widget.exercise.reps;
  bool get _isDone => _reps == _allReps;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _setRunning(bool isRunning) {
    _ticker?.cancel();
    if (isRunning) {
      _clock.start();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    } else {
      _clock.stop();
    }
    setState(() {});
  }

  void _count() {
    HapticFeedback.mediumImpact();
    setState(() => _reps++);
    if (_isDone) {
      _setRunning(false);
    } else if (!_clock.isRunning) {
      _setRunning(true);
    }
  }

  void _reset() {
    _setRunning(false);
    setState(() {
      _clock.reset();
      _reps = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final e = widget.exercise;
    // The last rep of a set still belongs to it.
    final set = _reps == 0 ? 1 : (_reps - 1) ~/ e.reps + 1;
    final inSet = _reps - (set - 1) * e.reps;
    final big = context.text.displaySmall!.copyWith(color: context.nabd.accent);
    Widget figure(String text, String label) => Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, textDirection: TextDirection.ltr, style: big),
        ),
        Text(label, textAlign: TextAlign.center, style: context.text.bodySmall),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(e.name.of(l10n.localeName), style: context.text.titleLarge),
        for (final cue in e.cues)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Icon(Icons.check, size: 20, color: context.nabd.accent),
              Expanded(child: Text(cue.of(l10n.localeName))),
            ],
          ),
        if (e.holdSeconds case final seconds?) Text(l10n.exerciseHold(seconds), style: context.text.titleSmall),
        Semantics(
          liveRegion: _reps > 0,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: figure('$inSet/${e.reps}', '${l10n.repsLabel} · ${l10n.setOf(set, e.sets)}')),
              // Read out every second otherwise.
              Expanded(
                child: ExcludeSemantics(excluding: _clock.isRunning, child: figure(clockText(_clock.elapsed), l10n.timeLabel)),
              ),
            ],
          ),
        ),
        LinearProgressIndicator(value: _reps / _allReps, minHeight: 8, borderRadius: BorderRadius.circular(4)),
        if (_isDone) Note(l10n.exerciseDone),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
          onPressed: _isDone ? null : _count,
          icon: const Icon(Icons.exposure_plus_1),
          label: Text(l10n.countRep),
        ),
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _isDone ? null : () => _setRunning(!_clock.isRunning),
                child: Text(
                  _clock.isRunning
                      ? l10n.pause
                      : _clock.elapsed > Duration.zero
                      ? l10n.resume
                      : l10n.startTimer,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            Expanded(
              child: OutlinedButton(
                onPressed: _reset,
                child: Text(l10n.resetSession, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
        Text(l10n.countYourself, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
      ],
    );
  }
}
