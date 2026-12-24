import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/contracts/physio_dtos.dart';
import 'package:nabd_mobile/features/physio/tracking/pose.dart';
import 'package:nabd_mobile/features/physio/tracking/rep_counter.dart';
import 'package:nabd_mobile/features/physio/tracking/sample_pose_source.dart';

ExerciseDto exercise(String key, String? joint, int? min, int? max) => ExerciseDto.fromJson({
  'key': key,
  'nameEn': key,
  'nameAr': key,
  'instructionsEn': '',
  'instructionsAr': '',
  'trackedJoint': joint,
  'minAngle': min,
  'maxAngle': max,
});

ExercisePrescriptionDto plan(int sets, int reps) => ExercisePrescriptionDto.fromJson({
  'id': 'p',
  'patientId': 'x',
  'doctorNameEn': 'D',
  'doctorNameAr': 'D',
  'exerciseKey': 'e',
  'sets': sets,
  'reps': reps,
});

/// Moves the joint through angles at 20 pictures a second, as a patient would.
class Mover {
  Mover(this.counter);

  final RepCounter counter;
  Duration _at = Duration.zero;

  void hold(double angle, {int milliseconds = 500, double likelihood = 1}) {
    for (var t = 0; t < milliseconds; t += 50) {
      counter.add(SamplePoseSource.poseWithAngle(counter.joint, angle, likelihood: likelihood), _at += const Duration(milliseconds: 50));
    }
  }

  void move(double from, double to, {int milliseconds = 1000}) {
    for (var t = 50; t <= milliseconds; t += 50) {
      hold(from + (to - from) * t / milliseconds, milliseconds: 50);
    }
  }

  void rep(double rest, double peak, {int milliseconds = 2000}) {
    move(rest, peak, milliseconds: milliseconds ~/ 2);
    hold(peak, milliseconds: 200);
    move(peak, rest, milliseconds: milliseconds ~/ 2);
    hold(rest, milliseconds: 300);
  }
}

void main() {
  RepCounter counterOf(String key, String joint, int min, int max, {int sets = 2, int reps = 3}) =>
      RepCounter.of(exercise(key, joint, min, max), plan(sets, reps))!;

  test('angles are right for every joint and side', () {
    for (final key in ['left_knee', 'right_knee', 'left_shoulder', 'right_elbow', 'right_hip', 'left_ankle']) {
      final joint = TrackedJoint.parse(key)!;
      for (final angle in [10.0, 90.0, 170.0]) {
        expect(joint.angleIn(SamplePoseSource.poseWithAngle(joint, angle)), closeTo(angle, 0.01), reason: '$key $angle');
      }
    }
    expect(TrackedJoint.parse('neck'), isNull);
    expect(TrackedJoint.parse(null), isNull);
    expect(TrackedJoint.parse('right_nose'), isNull);
  });

  test('each of the server’s tracked exercises counts, whichever end it rests at', () {
    for (final (key, joint, min, max, rest, target) in [
      ('squat', 'right_knee', 70, 170, 175.0, 72.0),
      ('knee_extension', 'right_knee', 90, 180, 92.0, 176.0),
      ('shoulder_raise', 'right_shoulder', 10, 90, 12.0, 90.0),
      ('new_exercise', 'left_elbow', 40, 160, 158.0, 42.0),
      ('new_exercise', 'left_elbow', 40, 160, 42.0, 158.0),
    ]) {
      final counter = counterOf(key, joint, min, max);
      final mover = Mover(counter)..hold(rest);
      expect(counter.status.cue, Cue.ready, reason: key);
      mover
        ..rep(rest, target)
        ..rep(rest, target);
      expect((counter.reps, counter.goodReps), (2, 2), reason: '$key from $rest');
    }
  });

  test('short, overdone and fast reps are told apart', () {
    final counter = counterOf('shoulder_raise', 'right_shoulder', 10, 90);
    final mover = Mover(counter)..hold(12);
    mover.rep(12, 65);
    expect(counter.status.cue, Cue.short);
    mover.rep(12, 125);
    expect(counter.status.cue, Cue.over);
    mover.rep(12, 90);
    // The last of the first set, so the rest between sets comes first.
    expect(counter.status, (reps: 3, set: 1, repInSet: 3, cue: Cue.setDone));
    mover.rep(12, 95, milliseconds: 600);
    expect(counter.status.cue, Cue.slower);
    expect(counter.measurements.map((m) => (m.isCorrect, m.feedback)), [
      (false, 'not_far_enough'),
      (false, 'too_far'),
      (true, 'good'),
      (true, 'too_fast'),
    ]);
    expect(counter.measurements.map((m) => m.repNumber), [1, 2, 3, 4]);
  });

  test('the cues follow the movement', () {
    final counter = counterOf('shoulder_raise', 'right_shoulder', 10, 90);
    final mover = Mover(counter)..hold(12);
    mover.move(12, 55);
    expect(counter.status.cue, Cue.further);
    mover
      ..move(55, 90)
      ..hold(90);
    expect(counter.status.cue, Cue.goBack);
    mover
      ..move(90, 125)
      ..hold(125);
    expect(counter.status.cue, Cue.tooFar);
  });

  test('sitting down before a knee extension is not a rep', () {
    final counter = counterOf('knee_extension', 'right_knee', 90, 180);
    final mover = Mover(counter)..hold(176);
    expect(counter.status.cue, Cue.start);
    mover
      ..move(176, 92)
      ..hold(92);
    expect(counter.reps, 0);
    mover.rep(92, 176);
    expect(counter.reps, 1);
  });

  test('fidgeting does not count, and neither does what the camera could not see', () {
    final counter = counterOf('squat', 'right_knee', 70, 170);
    final mover = Mover(counter)..hold(172);
    mover.rep(172, 130);
    expect(counter.reps, 0);

    mover.move(172, 75);
    mover.hold(75, milliseconds: 1500, likelihood: 0.2);
    expect(counter.status.cue, Cue.inView);
    mover
      ..move(75, 172)
      ..hold(172);
    expect(counter.reps, 0);
    mover.rep(172, 72);
    expect(counter.reps, 1);
  });

  test('a short glitch does not break a rep, and a pause drops it', () {
    final counter = counterOf('squat', 'right_knee', 70, 170);
    final mover = Mover(counter)..hold(172);
    mover
      ..move(172, 72)
      ..hold(72, milliseconds: 300, likelihood: 0)
      ..move(72, 172)
      ..hold(172);
    expect(counter.reps, 1);

    mover.move(172, 72);
    counter.interrupt();
    mover
      ..move(72, 172)
      ..hold(172);
    expect(counter.reps, 1);
  });

  test('sets add up, and counting stops at the end of the plan', () {
    final counter = counterOf('squat', 'right_knee', 70, 170);
    final mover = Mover(counter)..hold(172);
    expect(counter.status, (reps: 0, set: 1, repInSet: 0, cue: Cue.ready));
    for (var i = 0; i < 4; i++) {
      mover.rep(172, 72);
    }
    expect(counter.status, (reps: 4, set: 2, repInSet: 1, cue: Cue.good));
    expect(counter.setsDone, 2);
    for (var i = 0; i < 5; i++) {
      mover.rep(172, 72);
    }
    expect(counter.status, (reps: 6, set: 2, repInSet: 3, cue: Cue.allDone));
  });

  test('exercises the camera cannot follow have no counter', () {
    expect(RepCounter.of(exercise('neck_tilt', null, null, null), plan(2, 8)), isNull);
    expect(RepCounter.of(exercise('x', 'middle_back', 10, 90), plan(2, 8)), isNull);
  });

  group('the camera picture', () {
    PoseFrame frame({required bool isFront, required bool isIOS}) => PoseFrame.fromCamera(
      const {BodyPoint.rightKnee: PosePoint(Offset(100, 300), 1), BodyPoint.nose: PosePoint(Offset(240, 50), 1)},
      imageSize: isIOS ? const Size(480, 720) : const Size(720, 480),
      rotation: isFront ? 270 : 90,
      isFront: isFront,
      isIOS: isIOS,
    );

    test('Android lies on its side, and its front camera is shown mirrored', () {
      final back = frame(isFront: false, isIOS: false);
      expect(back.size, const Size(480, 720));
      expect(back.points[BodyPoint.rightKnee]!.position, const Offset(100, 300));
      final front = frame(isFront: true, isIOS: false);
      expect(front.points[BodyPoint.rightKnee]!.position, const Offset(380, 300));
      expect(front.points[BodyPoint.leftKnee], isNull);
    });

    test('an iPhone’s front picture is mirrored already, so its sides are swapped back', () {
      final front = frame(isFront: true, isIOS: true);
      expect(front.size, const Size(480, 720));
      expect(front.points[BodyPoint.leftKnee]!.position, const Offset(100, 300));
      expect(front.points[BodyPoint.rightKnee], isNull);
      expect(front.points[BodyPoint.nose]!.position, const Offset(240, 50));
      expect(frame(isFront: false, isIOS: true).points[BodyPoint.rightKnee], isNotNull);
    });
  });
}
