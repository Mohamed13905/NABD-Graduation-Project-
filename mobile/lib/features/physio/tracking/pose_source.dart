import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/physio_dtos.dart';
import 'pose.dart';

typedef OnPose = void Function(PoseFrame frame, Duration at);

/// Opens something that sees the patient's body. Another engine, such as a Python service, only needs these two classes.
abstract interface class PoseSources {
  bool get isAvailable;

  PoseSource open(ExerciseDto exercise);
}

/// Something that turns moving pictures into body points.
abstract interface class PoseSource {
  /// The name saved with the session.
  TrackingEngine get engine;

  /// Drawn figures instead of the patient. The screen says so.
  bool get isSample;

  bool get canSwitchCamera;

  /// Throws an ApiFailure when the camera cannot be used.
  Future<void> start(OnPose onPose);

  Future<void> switchCamera();

  /// Releases the camera. [start] may follow.
  Future<void> stop();

  /// Stops for good.
  Future<void> close();

  /// The live picture with [overlay] on top of it, in the shape of the picture.
  Widget preview(Widget overlay);
}
