import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/physio_dtos.dart';
import 'pose.dart';
import 'pose_source.dart';

/// For demo data on a computer and for tests, where there is no camera to use.
class SamplePoseSources implements PoseSources {
  const SamplePoseSources();

  @override
  bool get isAvailable => true;

  @override
  PoseSource open(ExerciseDto exercise) => SamplePoseSource(exercise);
}

/// A drawn figure that does the exercise. Every third rep stops too early.
class SamplePoseSource implements PoseSource {
  SamplePoseSource(this._exercise);

  static const _step = Duration(milliseconds: 50);
  static const _size = Size(300, 400);

  final ExerciseDto _exercise;
  Timer? _timer;
  int _ticks = 0;

  @override
  TrackingEngine get engine => TrackingEngine.mediaPipePose;

  @override
  bool get isSample => true;

  @override
  bool get canSwitchCamera => false;

  @override
  Future<void> start(OnPose onPose) async {
    final joint = TrackedJoint.parse(_exercise.trackedJoint)!;
    final (min, max) = (_exercise.minAngle!.toDouble(), _exercise.maxAngle!.toDouble());
    final (rest, target) = _exercise.key == 'squat' ? (max, min) : (min, max);
    _timer ??= Timer.periodic(_step, (_) {
      // Two seconds for each rep, after one second of rest.
      final time = ++_ticks * _step.inMilliseconds / 2000 - 0.5;
      final reach = time < 0
          ? 0.0
          : time.floor() % 3 == 2
          ? 0.7
          : 1.0;
      final progress = time < 0 ? 0.0 : (1 - cos(time * 2 * pi)) / 2 * reach;
      onPose(poseWithAngle(joint, rest + (target - rest) * progress), _step * _ticks);
    });
  }

  @override
  Future<void> switchCamera() async {}

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> close() => stop();

  @override
  Widget preview(Widget overlay) => AspectRatio(
    aspectRatio: _size.aspectRatio,
    child: ColoredBox(color: const Color(0xFF333333), child: overlay),
  );

  /// A standing figure with one joint bent to [angle].
  static PoseFrame poseWithAngle(TrackedJoint joint, double angle, {double likelihood = 1}) {
    final points = {..._standing};
    final center = points[joint.joint]!;
    final from = (points[joint.from]! - center).direction;
    final length = (points[joint.to]! - center).distance;
    final one = center + Offset.fromDirection(from + angle * pi / 180, length);
    final other = center + Offset.fromDirection(from - angle * pi / 180, length);
    // Both have the right angle. The limb moves away from the body, not across it.
    final moved = ((one.dx - _size.width / 2).abs() > (other.dx - _size.width / 2).abs()) ? one : other;
    final shift = moved - points[joint.to]!;
    points[joint.to] = moved;
    // What hangs on the moved point goes along.
    final next = switch (joint.to) {
      BodyPoint.leftElbow => BodyPoint.leftWrist,
      BodyPoint.rightElbow => BodyPoint.rightWrist,
      BodyPoint.leftAnkle => BodyPoint.leftFootIndex,
      BodyPoint.rightAnkle => BodyPoint.rightFootIndex,
      _ => null,
    };
    if (next != null) points[next] = points[next]! + shift;
    return PoseFrame(_size, points.map((point, position) => MapEntry(point, PosePoint(position, likelihood))));
  }

  static const _standing = {
    BodyPoint.nose: Offset(150, 60),
    BodyPoint.leftShoulder: Offset(178, 105),
    BodyPoint.rightShoulder: Offset(122, 105),
    BodyPoint.leftElbow: Offset(188, 155),
    BodyPoint.rightElbow: Offset(112, 155),
    BodyPoint.leftWrist: Offset(192, 200),
    BodyPoint.rightWrist: Offset(108, 200),
    BodyPoint.leftHip: Offset(168, 210),
    BodyPoint.rightHip: Offset(132, 210),
    BodyPoint.leftKnee: Offset(170, 285),
    BodyPoint.rightKnee: Offset(130, 285),
    BodyPoint.leftAnkle: Offset(171, 355),
    BodyPoint.rightAnkle: Offset(129, 355),
    BodyPoint.leftFootIndex: Offset(186, 370),
    BodyPoint.rightFootIndex: Offset(114, 370),
  };
}
