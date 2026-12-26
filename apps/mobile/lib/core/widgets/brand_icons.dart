import 'package:material_ui/material_ui.dart';

/// The round speech bubble of the mock-ups' first tab. Follows the
/// surrounding icon theme, like a font icon.
class BubbleIcon extends StatelessWidget {
  const BubbleIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(theme.size ?? 24),
      painter: _Bubble(theme.color ?? Colors.black),
    );
  }
}

class _Bubble extends CustomPainter {
  const _Bubble(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.scale(s);
    final bubble = Path.combine(
      PathOperation.union,
      Path()..addOval(const Rect.fromLTWH(2, 3, 20, 17)),
      Path()
        ..moveTo(5, 15)
        ..lineTo(3, 22)
        ..lineTo(11, 19)
        ..close(),
    );
    final dots = Path();
    for (final x in const [7.5, 12.0, 16.5]) {
      dots.addOval(Rect.fromCircle(center: Offset(x, 11.5), radius: 1.5));
    }
    canvas.drawPath(
      Path.combine(PathOperation.difference, bubble, dots),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Bubble oldDelegate) => oldDelegate.color != color;
}

/// Gold crown of the Premium card.
class CrownIcon extends StatelessWidget {
  const CrownIcon({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _Crown());
}

class _Crown extends CustomPainter {
  const _Crown();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final gold = Paint()..color = const Color(0xFFFFC531);
    canvas.drawPath(
      Path()
        ..moveTo(3, 7)
        ..lineTo(8, 11)
        ..lineTo(12, 4)
        ..lineTo(16, 11)
        ..lineTo(21, 7)
        ..lineTo(19, 17)
        ..lineTo(5, 17)
        ..close(),
      gold,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(5, 18.2, 19, 20.6, const Radius.circular(1)),
      gold,
    );
    for (final tip in const [
      Offset(3, 6.5),
      Offset(12, 3.8),
      Offset(21, 6.5),
    ]) {
      canvas.drawCircle(tip, 1.7, gold);
    }
  }

  @override
  bool shouldRepaint(_Crown oldDelegate) => false;
}
