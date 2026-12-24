import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/physio_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/access_problem.dart';
import '../../physio/presentation/skeleton_painter.dart';
import '../../physio/tracking/pose.dart';
import '../../physio/tracking/pose_source.dart';
import '../data/exercise_library.dart';
import '../data/preview_camera.dart';

/// Which joint the overlay marks for each area. Neck and posture show the shoulders.
TrackedJoint _jointOf(BodyArea? area) => TrackedJoint.parse(switch (area) {
  BodyArea.knee => 'right_knee',
  BodyArea.lowerBack => 'right_hip',
  _ => 'right_shoulder',
})!;

/// Moves the drawn figure when there is no camera to use, in the demo on a computer.
final _sampleMotion = ExerciseDto.fromJson(const {
  'key': 'shoulder_raise',
  'nameEn': '',
  'nameAr': '',
  'instructionsEn': '',
  'instructionsAr': '',
  'trackedJoint': 'right_shoulder',
  'minAngle': 20,
  'maxAngle': 90,
});

/// The patient's own live picture. It starts only when asked, and keeps and sends nothing.
///
/// The body lines on top come from the same [PoseSource] as the prescribed exercises. They only show what the camera sees.
// PLACEHOLDER: reps are not counted from them here, because the library's exercises have no approved angles yet. When they do,
// give each frame of [_CameraStageState._frame] to a RepCounter, as TrackingPage does.
class CameraStage extends StatefulWidget {
  const CameraStage({super.key, this.area});

  final BodyArea? area;

  @override
  State<CameraStage> createState() => _CameraStageState();
}

class _CameraStageState extends State<CameraStage> {
  late final _source = kIsWeb ? PreviewCamera() : context.read<PoseSources>().open(_sampleMotion);
  late final _lifecycle = AppLifecycleListener(onHide: _hide, onResume: _resume);
  final _frame = ValueNotifier<PoseFrame?>(null);

  /// Opening and closing the camera takes time, so each step waits for the one before.
  Future<void> _last = Future.value();

  /// What the patient asked for, which is not yet what the camera does.
  bool _isOn = false;
  bool _isReady = false;
  bool _wasHidden = false;
  ApiFailure? _failure;

  @override
  void initState() {
    super.initState();
    _source;
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _last.whenComplete(_source.close).ignore();
    _frame.dispose();
    super.dispose();
  }

  void _run(Future<void> Function() step, {bool opens = true}) {
    _frame.value = null;
    setState(() {
      _isOn = opens;
      _isReady = false;
      _failure = null;
    });
    _last = _last.then((_) async {
      if (!mounted) return;
      try {
        await step();
        if (mounted) setState(() => _isReady = opens);
      } on ApiFailure catch (e) {
        if (mounted) {
          setState(() {
            _failure = e;
            _isOn = false;
          });
        }
      }
    });
  }

  void _start() => _run(() => _source.start(_onPose));

  void _stop() => _run(_source.stop, opens: false);

  void _onPose(PoseFrame frame, Duration at) {
    if (mounted) _frame.value = frame;
  }

  /// Another app may need the camera, and nobody is exercising here.
  void _hide() {
    if (!_isOn || !_isReady) return;
    _wasHidden = true;
    _stop();
  }

  void _resume() {
    if (!_wasHidden) return;
    _wasHidden = false;
    _start();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Container(
            height: (MediaQuery.sizeOf(context).height * 0.5).clamp(280, 520),
            color: const Color(0xFF1B2830),
            child: _picture(l10n),
          ),
        ),
        if (_failure case final failure?)
          AccessProblem(
            failure: failure,
            message: failure.code == 'camera.denied' ? l10n.workspaceCameraDenied : l10n.workspaceCameraError,
            onRetry: _start,
          )
        else
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: _isOn
                    ? OutlinedButton.icon(
                        onPressed: _isReady ? _stop : null,
                        icon: const Icon(Icons.videocam_off_outlined),
                        label: Text(l10n.cameraStop),
                      )
                    : FilledButton.icon(onPressed: _start, icon: const Icon(Icons.videocam_outlined), label: Text(l10n.cameraStart)),
              ),
              if (_isReady && _source.canSwitchCamera)
                IconButton.filledTonal(
                  tooltip: l10n.switchCamera,
                  iconSize: 28,
                  onPressed: () => _run(_source.switchCamera),
                  icon: const Icon(Icons.cameraswitch_outlined),
                ),
            ],
          ),
        Text(l10n.cameraPrivate, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
      ],
    );
  }

  Widget _picture(L10n l10n) {
    if (!_isOn) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            spacing: 12,
            children: [
              const Icon(Icons.accessibility_new, size: 72, color: Colors.white),
              Text(
                l10n.cameraIntro,
                textAlign: TextAlign.center,
                style: context.text.bodyLarge!.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      );
    }
    if (!_isReady) return const Center(child: CircularProgressIndicator(color: Colors.white));
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          label: l10n.cameraLive,
          child: Center(
            child: _source.preview(
              CustomPaint(
                size: Size.infinite,
                painter: SkeletonPainter(
                  frame: _frame,
                  joint: _jointOf(widget.area),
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
