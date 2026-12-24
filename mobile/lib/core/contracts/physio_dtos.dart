import 'enums.dart';
import 'json.dart';

/// `GET /physio/exercises`. Without a tracked joint, the exercise is logged by hand only.
class ExerciseDto {
  ExerciseDto.fromJson(Json j)
    : key = j.read('key'),
      name = j.text('name'),
      instructions = j.text('instructions'),
      trackedJoint = j.read('trackedJoint'),
      minAngle = j.read('minAngle'),
      maxAngle = j.read('maxAngle');

  final String key;
  final LocalizedText name;
  final LocalizedText instructions;

  /// Such as `right_knee`.
  final String? trackedJoint;

  /// The range in degrees that a correct rep covers.
  final int? minAngle;
  final int? maxAngle;
}

/// `GET /physio/prescriptions`: one exercise a therapist gave to one patient.
class ExercisePrescriptionDto {
  ExercisePrescriptionDto.fromJson(Json j)
    : id = j.read('id'),
      patientId = j.read('patientId'),
      doctorName = j.text('doctorName'),
      exerciseKey = j.read('exerciseKey'),
      sets = j.read('sets'),
      reps = j.read('reps');

  final String id;
  final String patientId;
  final LocalizedText doctorName;
  final String exerciseKey;
  final int sets;

  /// In each set.
  final int reps;
}

/// `GET /physio/sessions`.
class PhysioSessionDto {
  PhysioSessionDto.fromJson(Json j)
    : id = j.read('id'),
      patientId = j.read('patientId'),
      prescriptionId = j.read('prescriptionId'),
      exerciseKey = j.read('exerciseKey'),
      engine = parseWire(TrackingEngine.values, j.read('engine')),
      completedAt = j.utc('completedAt'),
      setsDone = j.read('setsDone'),
      repsDone = j.read('repsDone'),
      painLevel = j.read('painLevel'),
      formScore = j.read('formScore'),
      confirmedAt = j.utcOrNull('confirmedAt'),
      doctorComment = j.read('doctorComment');

  final String id;
  final String patientId;
  final String prescriptionId;
  final String exerciseKey;
  final TrackingEngine engine;
  final DateTime completedAt;
  final int setsDone;

  /// In total.
  final int repsDone;
  final int painLevel;

  /// Percent of reps the camera found correct, worked out by the server. Null when logged by hand.
  final int? formScore;
  final DateTime? confirmedAt;
  final String? doctorComment;
}

/// `GET /patients`: a patient this doctor may see.
class PatientItemDto {
  PatientItemDto.fromJson(Json j) : id = j.read('id'), name = j.text('name');

  final String id;
  final LocalizedText name;
}

/// One rep the camera measured, for `POST /physio/sessions`.
class RepMeasurement {
  const RepMeasurement({
    required this.repNumber,
    required this.joint,
    required this.angle,
    required this.isCorrect,
    required this.feedback,
  });

  final int repNumber;
  final String joint;

  /// The furthest angle of the rep.
  final double angle;
  final bool isCorrect;
  final String feedback;

  Json toJson() => {'repNumber': repNumber, 'joint': joint, 'angle': angle, 'isCorrect': isCorrect, 'feedback': feedback};
}
