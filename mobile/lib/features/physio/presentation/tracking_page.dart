import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/physio_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../tracking/pose.dart';
import '../tracking/pose_source.dart';
import '../tracking/rep_counter.dart';
import 'skeleton_painter.dart';

/// What the camera measured, for the session form.
typedef TrackingResult = ({TrackingEngine engine, int sets, int goodReps, List<RepMeasurement> measurements});

/// The live picture with the skeleton, the rep count and one short cue. It returns a [TrackingResult].
class TrackingPage extends StatefulWidget {
  const TrackingPage({super.key, required this.exercise, required this.counter});

  final ExerciseDto exercise;
  final RepCounter counter;

  @override
  State<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends State<TrackingPage> {
  late final _source = context.read<PoseSources>().open(widget.exercise);
  late final _lifecycle = AppLifecycleListener(onHide: _hide, onResume: _resume);
  late final _status = ValueNotifier(widget.counter.status);
  final _progress = ValueNotifier(0.0);
  final _frame = ValueNotifier<PoseFrame?>(null);

  /// Opening and closing the camera takes time, so each step waits for the one before.
  Future<void> _last = Future.value();
  bool _isRunning = false;
  bool _isPaused = false;
  bool _wasHidden = false;
  ApiFailure? _failure;

  RepCounter get _counter => widget.counter;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _open();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _last.whenComplete(_source.close).ignore();
    _status.dispose();
    _progress.dispose();
    _frame.dispose();
    super.dispose();
  }

  Future<void> _queue(Future<void> Function() step) => _last = _last.then((_) async {
    try {
      await step();
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _failure = e);
    }
  });

  /// Another app needs the camera, and nobody is exercising here.
  void _hide() {
    _wasHidden = true;
    _counter.interrupt();
    setState(() => _isRunning = false);
    _queue(_source.stop);
  }

  void _resume() {
    if (!_wasHidden) return;
    _wasHidden = false;
    _open();
  }

  Future<void> _open() => _queue(() async {
    if (!mounted) return;
    setState(() => _failure = null);
    await _source.start(_onPose);
    if (mounted) setState(() => _isRunning = true);
  });

  Future<void> _switchCamera() {
    setState(() => _isRunning = false);
    _counter.interrupt();
    _frame.value = null;
    return _queue(() async {
      await _source.switchCamera();
      if (mounted) setState(() => _isRunning = true);
    });
  }

  void _onPose(PoseFrame frame, Duration at) {
    if (!mounted) return;
    _frame.value = frame;
    if (_isPaused) return;
    final before = _counter.reps;
    _counter.add(frame, at);
    _status.value = _counter.status;
    _progress.value = _counter.progress;
    if (_counter.reps > before) {
      SystemSound.play(SystemSoundType.click);
      HapticFeedback.mediumImpact();
      // Nothing is left to pause.
      if (_counter.isDone) setState(() {});
    }
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
      _counter.interrupt();
      _status.value = _counter.status;
    });
  }

  void _finish() => Navigator.of(context).pop<TrackingResult>(
    _counter.reps == 0
        ? null
        : (engine: _source.engine, sets: _counter.setsDone, goodReps: _counter.goodReps, measurements: [..._counter.measurements]),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final page = Scaffold(
      appBar: AppBar(
        title: Text(widget.exercise.name.of(l10n.localeName), overflow: TextOverflow.ellipsis),
        actions: [
          if (_isRunning && _source.canSwitchCamera)
            IconButton(tooltip: l10n.switchCamera, onPressed: _switchCamera, icon: const Icon(Icons.cameraswitch_outlined)),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _picture(l10n)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ValueListenableBuilder(
                    valueListenable: _status,
                    builder: (context, status, _) => _Panel(status: status, counter: _counter, isPaused: _isPaused),
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder(
                    valueListenable: _progress,
                    builder: (_, value, _) => ExcludeSemantics(child: LinearProgressIndicator(value: value, minHeight: 6)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isRunning && !_counter.isDone ? _togglePause : null,
                          child: Text(_isPaused ? l10n.resume : l10n.pause, textAlign: TextAlign.center),
                        ),
                      ),
                      Expanded(
                        child: FilledButton(
                          onPressed: _finish,
                          child: Text(l10n.finish, textAlign: TextAlign.center),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    // Going back keeps the counted reps, as Finish does.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: page,
    );
  }

  Widget _picture(L10n l10n) {
    if (_failure case final failure?) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ErrorNote(failure),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _open, child: Text(l10n.retry)),
        ],
      );
    }
    if (!_isRunning) return const Center(child: CircularProgressIndicator());
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: Colors.black,
          child: Center(
            child: _source.preview(
              CustomPaint(
                size: Size.infinite,
                painter: SkeletonPainter(
                  frame: _frame,
                  joint: _counter.joint,
                  color: context.colors.secondary,
                  jointColor: const Color(0xFFF2A93B),
                ),
              ),
            ),
          ),
        ),
        if (_source.isSample)
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Chip(label: Text(l10n.sampleMotion)),
            ),
          ),
      ],
    );
  }
}

/// Large, because the patient reads it from a few metres away.
class _Panel extends StatelessWidget {
  const _Panel({required this.status, required this.counter, required this.isPaused});

  final RepStatus status;
  final RepCounter counter;
  final bool isPaused;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final (text, color) = isPaused
        ? (l10n.cuePaused, context.nabd.muted)
        : switch (status.cue) {
            Cue.inView => (l10n.cueInView, context.nabd.warning),
            Cue.start => (l10n.cueStart, context.nabd.accent),
            Cue.ready => (l10n.cueReady, context.nabd.accent),
            Cue.further => (l10n.cueFurther, context.nabd.accent),
            Cue.goBack => (l10n.cueReturn, context.nabd.success),
            Cue.tooFar => (l10n.cueTooFar, context.nabd.warning),
            Cue.good => (l10n.cueGood, context.nabd.success),
            Cue.short => (l10n.cueShort, context.nabd.warning),
            Cue.over => (l10n.cueOver, context.nabd.warning),
            Cue.slower => (l10n.cueSlower, context.nabd.warning),
            Cue.setDone => (l10n.cueSetDone, context.nabd.success),
            Cue.allDone => (l10n.cueAllDone, context.nabd.success),
          };
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${status.repInSet}/${counter.repsPerSet}',
              textDirection: TextDirection.ltr,
              style: context.text.displaySmall!.copyWith(color: context.nabd.accent),
            ),
            Text(l10n.setOf(status.set, counter.sets), style: context.text.bodySmall),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(text, style: context.text.titleLarge!.copyWith(color: color)),
          ),
        ),
      ],
    );
  }
}
