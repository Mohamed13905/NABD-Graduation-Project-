import 'package:material_ui/material_ui.dart';

/// The NABD mark: a heart drawn by a stethoscope, with a pulse inside.
class NabdLogo extends StatelessWidget {
  const NabdLogo({super.key, required this.size, required this.color});

  /// The width.
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size(size, size * 0.9), painter: _LogoPainter(color)),
  );
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 7;
    final heart = Path()
      ..moveTo(73, 74)
      ..cubicTo(66, 83, 58, 88, 50, 83)
      ..cubicTo(28, 69, 5, 52, 5, 29)
      ..cubicTo(5, 14, 16, 5, 28, 5)
      ..cubicTo(38, 5, 46, 10, 50, 18)
      ..cubicTo(54, 10, 62, 5, 72, 5)
      ..cubicTo(85, 5, 95, 15, 95, 29)
      ..cubicTo(95, 34, 93, 39, 91, 43);
    final pulse = Path()
      ..moveTo(19, 42)
      ..lineTo(35, 42)
      ..lineTo(42, 25)
      ..lineTo(50, 57)
      ..lineTo(57, 34)
      ..lineTo(61, 42)
      ..lineTo(73, 42);
    canvas
      ..drawPath(heart, line)
      ..drawPath(pulse, line..strokeWidth = 5)
      ..drawCircle(const Offset(82, 63), 12, line..strokeWidth = 5)
      ..drawCircle(const Offset(82, 63), 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color;
}
