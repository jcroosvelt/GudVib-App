import 'package:material_ui/material_ui.dart';

/// The curved lower edge of the profile cover.
class CoverWave extends CustomPainter {
  const CoverWave(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, h)
        ..cubicTo(w * 0.2, h, w * 0.25, 0, w * 0.5, 0)
        ..cubicTo(w * 0.75, 0, w * 0.8, h, w, h)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(CoverWave oldDelegate) => oldDelegate.color != color;
}
