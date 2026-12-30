import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The bubbles of GudVib: ten shapes of its own.
enum BubbleShape {
  wave,
  drop,
  leaf,
  ticket,
  cloud,
  crystal,
  comic,
  fold,
  echo,
  pebble,
}

const bubbleStyles = 10;

BubbleShape _shapeOf(int style) =>
    BubbleShape.values[style >= 0 && style < bubbleStyles ? style : 0];

/// Room the shape takes around the text.
EdgeInsets bubbleInsets(int style) => switch (_shapeOf(style)) {
  BubbleShape.wave => const EdgeInsets.only(bottom: 5),
  BubbleShape.cloud => const EdgeInsets.all(5),
  BubbleShape.ticket ||
  BubbleShape.crystal => const EdgeInsets.symmetric(horizontal: 5),
  BubbleShape.fold => const EdgeInsets.only(top: 4),
  _ => EdgeInsets.zero,
};

/// The bubble of [style]; [mine] points to the right, the others to the left.
Decoration bubbleDecoration(
  int style, {
  required bool mine,
  required Color? fill,
  required Color edge,
  double corners = 18,
}) {
  final shape = _shapeOf(style);
  final gradient = shape == BubbleShape.echo && fill != null
      ? LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [fill, Color.lerp(fill, const Color(0xFF7C4DFF), 0.55)!],
        )
      : null;
  return ShapeDecoration(
    color: gradient == null ? fill : null,
    gradient: gradient,
    shape: _BubbleBorder(shape, mine, edge, fill, corners),
    shadows: switch (shape) {
      // A hard shadow, as printed.
      BubbleShape.comic => [BoxShadow(color: edge, offset: const Offset(3, 3))],
      // Two echoes of the bubble behind it.
      BubbleShape.echo when fill != null => [
        BoxShadow(
          color: fill.withValues(alpha: 0.18),
          offset: Offset(mine ? 10 : -10, 8),
        ),
        BoxShadow(
          color: fill.withValues(alpha: 0.38),
          offset: Offset(mine ? 5 : -5, 4),
        ),
      ],
      _ => null,
    },
  );
}

class _BubbleBorder extends ShapeBorder {
  const _BubbleBorder(
    this.shape,
    this.mine,
    this.edge,
    this.fill,
    this.corners,
  );

  /// Roundness chosen in the settings, 18 as drawn.
  final double corners;

  final BubbleShape shape;
  final bool mine;
  final Color edge;
  final Color? fill;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  ShapeBorder scale(double t) => this;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final w = rect.width;
    final h = rect.height;
    var path = _draw(w, h);
    if (!mine) {
      path = path.transform(
        (Matrix4.identity()
              ..translateByDouble(w, 0, 0, 1)
              ..scaleByDouble(-1, 1, 1, 1))
            .storage,
      );
    }
    return path.shift(rect.topLeft);
  }

  static RRect _round(double w, double h, double radius) =>
      RRect.fromLTRBR(0, 0, w, h, Radius.circular(radius));

  /// The shape of one of my messages, from (0, 0) to ([w], [h]).
  Path _draw(double w, double h) {
    final r = math.min(corners, h / 2);
    // The other roundings follow the same choice.
    final part = corners / 18;
    switch (shape) {
      case BubbleShape.wave:
        // The bottom edge ripples like a sound wave.
        final waves = math.max(3, (w / 26).round());
        final step = w / waves;
        final base = h - 3;
        final path = Path()
          ..moveTo(0, r)
          ..quadraticBezierTo(0, 0, r, 0)
          ..lineTo(w - r, 0)
          ..quadraticBezierTo(w, 0, w, r)
          ..lineTo(w, base);
        for (var i = 0; i < waves; i++) {
          final x = w - step * i;
          path.quadraticBezierTo(
            x - step / 2,
            base + (i.isEven ? 6 : -6),
            x - step,
            base,
          );
        }
        return path..close();
      case BubbleShape.drop:
        // A drop of water running to its corner.
        final big = Radius.circular(math.min(24 * part, h / 2));
        return Path()
          ..moveTo(0, big.y)
          ..arcToPoint(Offset(big.x, 0), radius: big)
          ..lineTo(w - big.x, 0)
          ..arcToPoint(Offset(w, big.y), radius: big)
          ..cubicTo(w, h - 10, w + 2, h - 2, w + 9, h + 4)
          ..cubicTo(w - 4, h + 3, w - 12, h, w - 20, h)
          ..lineTo(big.x, h)
          ..arcToPoint(Offset(0, h - big.y), radius: big)
          ..close();
      case BubbleShape.leaf:
        final a = math.min(30.0 * part, h * 0.75);
        return Path()
          ..moveTo(0, a)
          ..quadraticBezierTo(0, 0, a, 0)
          ..lineTo(w - 3, 0)
          ..quadraticBezierTo(w, 0, w, 3)
          ..lineTo(w, h - a)
          ..quadraticBezierTo(w, h, w - a, h)
          ..lineTo(3, h)
          ..quadraticBezierTo(0, h, 0, h - 3)
          ..close();
      case BubbleShape.ticket:
        final notch = math.min(7.0, h / 5);
        final body = Path()..addRRect(_round(w, h, 10 * part));
        final holes = Path()
          ..addOval(Rect.fromCircle(center: Offset(0, h / 2), radius: notch))
          ..addOval(Rect.fromCircle(center: Offset(w, h / 2), radius: notch));
        return Path.combine(PathOperation.difference, body, holes);
      case BubbleShape.cloud:
        var path = Path()
          ..addRRect(
            RRect.fromLTRBR(4, 4, w - 4, h - 4, const Radius.circular(14)),
          );
        void puff(double x, double y) {
          path = Path.combine(
            PathOperation.union,
            path,
            Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: 8)),
          );
        }

        final across = math.max(3, (w / 16).round());
        for (var i = 0; i < across; i++) {
          final x = 10 + (w - 20) * i / (across - 1);
          puff(x, 8);
          puff(x, h - 8);
        }
        final down = math.max(2, (h / 16).round());
        for (var i = 0; i < down; i++) {
          final y = down == 1 ? h / 2 : 10 + (h - 20) * i / (down - 1);
          puff(8, y);
          puff(w - 8, y);
        }
        return path;
      case BubbleShape.crystal:
        // Cut like a gem, pointed on both sides.
        final cut = math.min(14.0, h / 2);
        return Path()
          ..moveTo(cut, 0)
          ..lineTo(w - cut, 0)
          ..lineTo(w, h / 2)
          ..lineTo(w - cut, h)
          ..lineTo(cut, h)
          ..lineTo(0, h / 2)
          ..close();
      case BubbleShape.comic:
        return Path()
          ..moveTo(r, 0)
          ..lineTo(w - r, 0)
          ..quadraticBezierTo(w, 0, w, r)
          ..lineTo(w, h - r)
          ..quadraticBezierTo(w, h, w - r, h)
          ..lineTo(w - 14, h)
          ..lineTo(w - 6, h + 9)
          ..lineTo(w - 30, h)
          ..lineTo(r, h)
          ..quadraticBezierTo(0, h, 0, h - r)
          ..lineTo(0, r)
          ..quadraticBezierTo(0, 0, r, 0)
          ..close();
      case BubbleShape.fold:
        // A note with its corner turned.
        return Path()
          ..moveTo(6, 0)
          ..lineTo(w - 16, 0)
          ..lineTo(w, 16)
          ..lineTo(w, h - 6)
          ..quadraticBezierTo(w, h, w - 6, h)
          ..lineTo(6, h)
          ..quadraticBezierTo(0, h, 0, h - 6)
          ..lineTo(0, 6)
          ..quadraticBezierTo(0, 0, 6, 0)
          ..close();
      case BubbleShape.echo:
        return Path()..addRRect(_round(w, h, r));
      case BubbleShape.pebble:
        // A stone smoothed by the river: no two sides alike.
        final a = math.min(22.0 * part, h / 2);
        return Path()
          ..moveTo(0, a)
          ..cubicTo(0, 2, a * 0.4, 0, a * 1.4, 1)
          ..cubicTo(w * 0.45, 4, w * 0.6, -2, w - a * 0.8, 1)
          ..cubicTo(w - 1, 3, w + 2, a * 0.6, w, a)
          ..cubicTo(w - 3, h - a * 0.4, w, h, w - a * 1.3, h - 1)
          ..cubicTo(w * 0.55, h - 4, w * 0.4, h + 3, a, h - 1)
          ..cubicTo(2, h - 3, 0, h - a * 0.5, 0, h - a)
          ..close();
    }
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (shape == BubbleShape.comic) {
      canvas.drawPath(
        getOuterPath(rect),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = edge,
      );
    }
    if (shape == BubbleShape.fold) {
      final x = mine ? rect.right - 16 : rect.left + 16;
      final corner = mine ? rect.right : rect.left;
      canvas.drawPath(
        Path()
          ..moveTo(x, rect.top)
          ..lineTo(x, rect.top + 16)
          ..lineTo(corner, rect.top + 16)
          ..close(),
        Paint()..color = Color.lerp(fill ?? edge, Colors.black, 0.25)!,
      );
    }
  }
}
