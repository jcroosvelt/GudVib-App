import 'package:material_ui/material_ui.dart';

/// The icons of the four tabs, drawn around the wave of the logo. Like a font
/// icon, each follows the surrounding icon theme.
enum TabGlyph { chats, spaces, statuses, calls }

class TabIcon extends StatelessWidget {
  const TabIcon(this.glyph, {super.key});

  final TabGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(theme.size ?? 24),
      painter: _Tab(glyph, theme.color ?? Colors.black),
    );
  }
}

/// Drawn on a grid of 24.
class _Tab extends CustomPainter {
  const _Tab(this.glyph, this.color);

  final TabGlyph glyph;
  final Color color;

  Paint _line(double width, {bool cut = false}) => Paint()
    ..color = color
    ..blendMode = cut ? BlendMode.clear : BlendMode.srcOver
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static Path _bubble(Rect body) => Path.combine(
    PathOperation.union,
    Path()..addOval(body),
    Path()
      ..moveTo(body.left + body.width * .17, body.top + body.height * .72)
      ..lineTo(body.left + body.width * .06, body.bottom + body.height * .17)
      ..lineTo(body.left + body.width * .48, body.bottom - body.height * .05)
      ..close(),
  );

  /// The wave of the logo, centred on [at], [w] wide.
  static Path _wave(Offset at, double w) => Path()
    ..moveTo(at.dx - w / 2, at.dy + w * .10)
    ..cubicTo(
      at.dx - w * .34,
      at.dy - w * .30,
      at.dx - w * .12,
      at.dy - w * .24,
      at.dx,
      at.dy,
    )
    ..cubicTo(
      at.dx + w * .12,
      at.dy + w * .24,
      at.dx + w * .34,
      at.dy + w * .30,
      at.dx + w / 2,
      at.dy - w * .10,
    );

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    // A layer of its own, so that what is cut out shows what is behind.
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.scale(size.width / 24);
    switch (glyph) {
      case TabGlyph.chats:
        canvas.drawPath(_bubble(const Rect.fromLTWH(2, 2.5, 20, 17)), fill);
        canvas.drawPath(_wave(const Offset(12, 11), 11), _line(2.3, cut: true));
      case TabGlyph.spaces:
        canvas.drawPath(_bubble(const Rect.fromLTWH(9, 1.5, 14, 12)), fill);
        final front = _bubble(const Rect.fromLTWH(1, 7, 17, 13.5));
        canvas.drawPath(front, _line(2.6, cut: true));
        canvas.drawPath(front, fill);
        canvas.drawPath(_wave(const Offset(9.5, 13.8), 9), _line(2, cut: true));
      case TabGlyph.statuses:
        // A media card: play, over the wave.
        canvas.drawRRect(
          RRect.fromLTRBR(2, 2.5, 22, 21.5, const Radius.circular(5.5)),
          fill,
        );
        final play = Path()
          ..moveTo(9.4, 5.6)
          ..lineTo(15.4, 9.1)
          ..lineTo(9.4, 12.6)
          ..close();
        canvas.drawPath(play, Paint()..blendMode = BlendMode.clear);
        // The same outline, to round its corners.
        canvas.drawPath(play, _line(1.2, cut: true));
        canvas.drawPath(
          _wave(const Offset(12, 16.8), 12),
          _line(2.1, cut: true),
        );
      case TabGlyph.calls:
        canvas.drawPath(
          Path()
            ..moveTo(7, 6)
            ..cubicTo(5.5, 11.5, 12.5, 18.5, 18, 17),
          _line(3),
        );
        canvas.drawLine(
          const Offset(6.6, 5.4),
          const Offset(8.6, 8.4),
          _line(5),
        );
        canvas.drawLine(
          const Offset(15.6, 15.4),
          const Offset(18.6, 17.4),
          _line(5),
        );
        canvas.drawPath(_wave(const Offset(17, 6.2), 9), _line(2.1));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Tab oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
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
