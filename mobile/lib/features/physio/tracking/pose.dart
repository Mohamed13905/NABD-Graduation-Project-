import 'dart:math';
import 'dart:ui';

/// The body points the exercises need. Left and right are the person's own.
enum BodyPoint {
  nose,
  leftShoulder,
  rightShoulder,
  leftElbow,
  rightElbow,
  leftWrist,
  rightWrist,
  leftHip,
  rightHip,
  leftKnee,
  rightKnee,
  leftAnkle,
  rightAnkle,
  leftFootIndex,
  rightFootIndex;

  /// The same point on the other side of the body.
  BodyPoint get opposite => name.startsWith('left')
      ? values.byName(name.replaceFirst('left', 'right'))
      : name.startsWith('right')
      ? values.byName(name.replaceFirst('right', 'left'))
      : this;
}

/// Where a point is in the picture, and how sure the engine is, from 0 to 1.
class PosePoint {
  const PosePoint(this.position, this.likelihood);

  final Offset position;
  final double likelihood;

  bool get isSure => likelihood >= 0.5;
}

/// One picture's body points, in the same upright view as the preview on the screen.
class PoseFrame {
  const PoseFrame(this.size, this.points);

  /// Turns an engine's answer into the view on the screen.
  ///
  /// [imageSize] and [rotation] describe the camera's own picture. Android gives it lying on its side, and shows the front
  /// camera mirrored. iPhones turn and mirror the picture before the engine sees it, so there a right knee looks like a left one.
  factory PoseFrame.fromCamera(
    Map<BodyPoint, PosePoint> points, {
    required Size imageSize,
    required int rotation,
    required bool isFront,
    required bool isIOS,
  }) {
    final size = !isIOS && rotation % 180 == 90 ? imageSize.flipped : imageSize;
    return PoseFrame(size, {
      for (final MapEntry(:key, :value) in points.entries)
        if (isIOS && isFront)
          key.opposite: value
        else
          key: isFront ? PosePoint(Offset(size.width - value.position.dx, value.position.dy), value.likelihood) : value,
    });
  }

  final Size size;
  final Map<BodyPoint, PosePoint> points;

  /// The lines of the drawn skeleton.
  static const bones = [
    (BodyPoint.leftShoulder, BodyPoint.rightShoulder),
    (BodyPoint.leftHip, BodyPoint.rightHip),
    (BodyPoint.leftShoulder, BodyPoint.leftElbow),
    (BodyPoint.leftElbow, BodyPoint.leftWrist),
    (BodyPoint.leftShoulder, BodyPoint.leftHip),
    (BodyPoint.leftHip, BodyPoint.leftKnee),
    (BodyPoint.leftKnee, BodyPoint.leftAnkle),
    (BodyPoint.leftAnkle, BodyPoint.leftFootIndex),
    (BodyPoint.rightShoulder, BodyPoint.rightElbow),
    (BodyPoint.rightElbow, BodyPoint.rightWrist),
    (BodyPoint.rightShoulder, BodyPoint.rightHip),
    (BodyPoint.rightHip, BodyPoint.rightKnee),
    (BodyPoint.rightKnee, BodyPoint.rightAnkle),
    (BodyPoint.rightAnkle, BodyPoint.rightFootIndex),
  ];
}

/// A joint and its two neighbours, whose lines form the angle.
class TrackedJoint {
  const TrackedJoint._(this.key, this.from, this.joint, this.to);

  /// Reads the server's name, such as `right_knee`. Null when the camera cannot measure it.
  static TrackedJoint? parse(String? key) {
    final parts = key?.split('_');
    if (parts == null || parts.length != 2 || (parts.first != 'left' && parts.first != 'right')) return null;
    final names = switch (parts.last) {
      'shoulder' => ('Hip', 'Shoulder', 'Elbow'),
      'elbow' => ('Shoulder', 'Elbow', 'Wrist'),
      'hip' => ('Shoulder', 'Hip', 'Knee'),
      'knee' => ('Hip', 'Knee', 'Ankle'),
      'ankle' => ('Knee', 'Ankle', 'FootIndex'),
      _ => null,
    };
    if (names == null) return null;
    BodyPoint point(String name) => BodyPoint.values.byName('${parts.first}$name');
    return TrackedJoint._(key!, point(names.$1), point(names.$2), point(names.$3));
  }

  final String key;
  final BodyPoint from;
  final BodyPoint joint;
  final BodyPoint to;

  /// An arm is seen best from the front, and a leg from the side.
  bool get isSeenFromTheFront => key.endsWith('shoulder') || key.endsWith('elbow');

  /// From 0 (folded) to 180 (straight), or null when a point is not clearly seen.
  double? angleIn(PoseFrame frame) {
    final (a, b, c) = (frame.points[from], frame.points[joint], frame.points[to]);
    if (a == null || b == null || c == null || !a.isSure || !b.isSure || !c.isSure) return null;
    final first = a.position - b.position;
    final second = c.position - b.position;
    if (first.distance == 0 || second.distance == 0) return null;
    final turn = (first.direction - second.direction).abs() * 180 / pi;
    return turn > 180 ? 360 - turn : turn;
  }
}
