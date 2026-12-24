import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../tracking/pose.dart';

/// Draws the body over the camera picture, with the followed joint in another colour.
class SkeletonPainter extends CustomPainter {
  SkeletonPainter({required this.frame, required this.joint, required this.color, required this.jointColor}) : super(repaint: frame);

  final ValueListenable<PoseFrame?> frame;
  final TrackedJoint joint;
  final Color color;
  final Color jointColor;

  @override
  void paint(Canvas canvas, Size size) {
    final pose = frame.value;
    if (pose == null) return;
    Offset place(PosePoint p) => Offset(p.position.dx / pose.size.width * size.width, p.position.dy / pose.size.height * size.height);
    PosePoint? sure(BodyPoint point) => switch (pose.points[point]) {
      final p? when p.isSure => p,
      _ => null,
    };
    final followed = {joint.from, joint.joint, joint.to};
    final line = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in PoseFrame.bones) {
      if ((sure(a), sure(b)) case (final from?, final to?)) {
        final isFollowed = followed.contains(a) && followed.contains(b);
        canvas.drawLine(
          place(from),
          place(to),
          line
            ..color = isFollowed ? jointColor : color
            ..strokeWidth = isFollowed ? 7 : 4,
        );
      }
    }
    for (final point in BodyPoint.values) {
      if (sure(point) case final p?) {
        canvas.drawCircle(place(p), point == joint.joint ? 9 : 5, Paint()..color = followed.contains(point) ? jointColor : Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(SkeletonPainter old) => old.frame != frame || old.color != color || old.jointColor != jointColor;
}
