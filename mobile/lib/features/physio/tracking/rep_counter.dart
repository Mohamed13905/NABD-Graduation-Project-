import '../../../core/contracts/physio_dtos.dart';
import 'pose.dart';

/// What to tell the patient now.
enum Cue { inView, start, ready, further, goBack, tooFar, good, short, over, slower, setDone, allDone }

/// What the screen shows. A record, so an unchanged one causes no repaint.
typedef RepStatus = ({int reps, int set, int repInSet, Cue cue});

/// Counts reps from the angle of one joint, and says how each one went.
///
/// A rep goes from the resting angle to the target and back. The server gives the range of a correct rep,
/// so the far end of it is the target. This is simple geometry on a flat picture, not a medical assessment.
class RepCounter {
  RepCounter({required this.joint, required this.min, required this.max, required this.sets, required this.repsPerSet, this._restsAtMax});

  /// Null when the camera cannot follow this exercise.
  static RepCounter? of(ExerciseDto exercise, ExercisePrescriptionDto plan) {
    final joint = TrackedJoint.parse(exercise.trackedJoint);
    final (min, max) = (exercise.minAngle, exercise.maxAngle);
    if (joint == null || min == null || max == null || max - min < 20) return null;
    return RepCounter(
      joint: joint,
      min: min.toDouble(),
      max: max.toDouble(),
      sets: plan.sets,
      repsPerSet: plan.reps,
      restsAtMax: _knownRest[exercise.key],
    );
  }

  /// The server does not say at which end an exercise rests. For the ones it starts with, this does:
  /// a squat begins standing with straight knees, the others begin with the joint bent or the arm down.
  /// For any other exercise, it is the end where the patient first keeps still.
  static const _knownRest = {'squat': true, 'knee_extension': false, 'shoulder_raise': false};

  /// Degrees before the target that still count as reaching it, and past it that are still fine.
  static const _before = 10.0;
  static const _past = 15.0;
  static const _steadyFrames = 5;
  static const _shortestRep = Duration(milliseconds: 1500);
  static const _lostAfter = Duration(seconds: 1);

  final TrackedJoint joint;
  final double min;
  final double max;
  final int sets;
  final int repsPerSet;

  final measurements = <RepMeasurement>[];
  bool? _restsAtMax;
  int _steady = 0;
  bool _isArmed = false;
  double? _angle;
  Duration? _seenAt;
  Duration? _startedAt;
  double _peak = 0;
  Cue _cue = Cue.start;

  int get reps => measurements.length;
  int get goodReps => measurements.where((m) => m.isCorrect).length;
  bool get isDone => reps >= sets * repsPerSet;

  /// Sets begun, as the server wants at least one.
  int get setsDone => (reps / repsPerSet).ceil().clamp(1, sets);

  RepStatus get status {
    // The last rep of a set still belongs to it.
    final set = reps == 0 ? 0 : (reps - 1) ~/ repsPerSet;
    final isNextSet = reps > 0 && reps % repsPerSet == 0 && !isDone && _cue != Cue.setDone;
    return isNextSet
        ? (reps: reps, set: set + 2, repInSet: 0, cue: _cue)
        : (reps: reps, set: set + 1, repInSet: reps - set * repsPerSet, cue: _cue);
  }

  /// Takes one picture. [at] is any clock that only moves forward.
  void add(PoseFrame frame, Duration at) {
    if (isDone) return;
    final seen = joint.angleIn(frame);
    if (seen == null) {
      if (_seenAt == null || at - _seenAt! > _lostAfter) {
        // The movement in between was not seen, so it is not counted.
        _forget();
        _cue = Cue.inView;
      }
      return;
    }
    _seenAt = at;
    // Smooths the small jumps between pictures.
    final angle = _angle = _angle == null ? seen : _angle! * 0.5 + seen * 0.5;
    if (!_isArmed) {
      _waitForRest(angle);
    } else {
      _follow(angle, at);
    }
  }

  /// Drops an unfinished rep, such as when the patient pauses. The next one starts from rest again.
  void interrupt() {
    if (isDone) return;
    _forget();
    _cue = Cue.start;
  }

  void _forget() {
    _isArmed = false;
    _steady = 0;
    _startedAt = null;
    _angle = null;
  }

  void _waitForRest(double angle) {
    final isLow = angle <= min + 20;
    final isHigh = angle >= max - 20;
    final isAtRest = switch (_restsAtMax) {
      null => isLow || isHigh,
      true => isHigh,
      false => isLow,
    };
    _steady = isAtRest ? _steady + 1 : 0;
    if (_steady < _steadyFrames) {
      if (_cue == Cue.inView) _cue = Cue.start;
      return;
    }
    _restsAtMax ??= isHigh;
    _isArmed = true;
    _cue = Cue.ready;
  }

  /// 0 at rest and 1 at the target.
  double _progress(double angle) => _restsAtMax! ? (max - angle) / (max - min) : (angle - min) / (max - min);

  double get _target => _restsAtMax! ? min : max;

  /// Degrees past the target. Negative before it.
  double _beyond(double angle) => _restsAtMax! ? _target - angle : angle - _target;

  void _follow(double angle, Duration at) {
    final progress = _progress(angle);
    if (_startedAt == null) {
      if (progress < 0.25) return;
      _startedAt = at;
      _peak = angle;
    }
    if (_beyond(angle) > _beyond(_peak)) _peak = angle;
    if (progress <= 0.2) return _finish(at);
    final beyond = _beyond(_peak);
    _cue = beyond > _past
        ? Cue.tooFar
        : beyond >= -_before
        ? Cue.goBack
        : Cue.further;
  }

  void _finish(Duration at) {
    final time = at - _startedAt!;
    _startedAt = null;
    // Less than half the way is fidgeting, not a rep.
    if (_progress(_peak) < 0.5) {
      _cue = Cue.ready;
      return;
    }
    final beyond = _beyond(_peak);
    final isShort = beyond < -_before;
    final isOver = beyond > _past;
    final isFast = time < _shortestRep;
    measurements.add(
      RepMeasurement(
        repNumber: reps + 1,
        joint: joint.key,
        angle: (_peak.clamp(0, 180) * 10).round() / 10,
        // Only the angle decides, as on the server. Speed is advice.
        isCorrect: !isShort && !isOver,
        feedback: isShort
            ? 'not_far_enough'
            : isOver
            ? 'too_far'
            : isFast
            ? 'too_fast'
            : 'good',
      ),
    );
    _cue = isDone
        ? Cue.allDone
        : reps % repsPerSet == 0
        ? Cue.setDone
        : isShort
        ? Cue.short
        : isOver
        ? Cue.over
        : isFast
        ? Cue.slower
        : Cue.good;
  }

  /// Where the movement is now, from 0 at rest to 1 at the target.
  double get progress => _angle == null || _restsAtMax == null ? 0 : _progress(_angle!).clamp(0, 1);
}
