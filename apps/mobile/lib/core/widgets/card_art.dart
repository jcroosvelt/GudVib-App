// The drawn headers of the cards: each subject has its own scene, so that a
// poll, a list, a capsule or a wallet is known before a word is read.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

enum CardScene { poll, tasks, capsule, wallet }

/// The colours of each scene, dark enough under white writing.
const _grounds = {
  CardScene.poll: [Color(0xFF1B2A8F), Color(0xFF2F6BFF)],
  CardScene.tasks: [Color(0xFF05514A), Color(0xFF0E8C74)],
  CardScene.capsule: [Color(0xFF0B0A2A), Color(0xFF34206E)],
  CardScene.wallet: [Color(0xFF07122E), Color(0xFF133C8C)],
};

/// Choices and items take turns with these.
const choiceColors = [
  Color(0xFF2F6BFF),
  Color(0xFFE85D33),
  Color(0xFF0E9F8A),
  Color(0xFF8A4FE0),
  Color(0xFFC68A00),
  Color(0xFFD63B7A),
];

class CardArt extends StatelessWidget {
  const CardArt(this.scene, {required this.child, this.radius = 18, super.key});

  final CardScene scene;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _grounds[scene]!,
        ),
      ),
      child: CustomPaint(
        painter: _Scene(scene),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: child,
        ),
      ),
    ),
  );
}

class _Scene extends CustomPainter {
  const _Scene(this.scene);

  final CardScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(scene.index + 7);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final fill = Paint();
    final w = size.width;
    final h = size.height;
    switch (scene) {
      case CardScene.poll:
        // A skyline of answers, in the corner.
        const heights = [0.35, 0.7, 0.5, 0.95];
        for (var i = 0; i < heights.length; i++) {
          final tall = h * heights[i] * 0.55;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(w - 92 + i * 22, h - tall, 15, tall + 8),
              const Radius.circular(8),
            ),
            fill..color = choiceColors[(i + 1) % 6].withValues(alpha: 0.45),
          );
        }
        for (var i = 0; i < 14; i++) {
          canvas.drawCircle(
            Offset(random.nextDouble() * w, random.nextDouble() * h),
            1.2 + random.nextDouble() * 2.5,
            fill..color = Colors.white.withValues(alpha: 0.25),
          );
        }
      case CardScene.tasks:
        // A trail of ticks climbing to the right.
        line
          ..strokeWidth = 5
          ..color = Colors.white.withValues(alpha: 0.13);
        for (var i = 0; i < 4; i++) {
          final x = w - 180 + i * 28.0;
          final y = h - 12 - i * 5.0;
          canvas.drawPath(
            Path()
              ..moveTo(x, y)
              ..relativeLineTo(6, 7)
              ..relativeLineTo(12, -15),
            line,
          );
        }
        canvas.drawCircle(
          Offset(w - 6, 4),
          h * 0.55,
          fill..color = const Color(0xFF7CF0BD).withValues(alpha: 0.14),
        );
      case CardScene.capsule:
        for (var i = 0; i < 44; i++) {
          canvas.drawCircle(
            Offset(random.nextDouble() * w, random.nextDouble() * h),
            0.5 + random.nextDouble() * 1.4,
            fill
              ..color = Colors.white.withValues(
                alpha: 0.2 + random.nextDouble() * 0.6,
              ),
          );
        }
        // A planet and its orbit.
        final centre = Offset(w - 26, 24);
        canvas
          ..drawCircle(centre, 15, fill..color = const Color(0xFFFFC76B))
          ..drawCircle(
            centre.translate(-5, -5),
            4,
            fill..color = const Color(0x66FFFFFF),
          )
          ..save()
          ..translate(centre.dx, centre.dy)
          ..rotate(-0.4)
          ..drawOval(
            Rect.fromCenter(center: Offset.zero, width: 56, height: 16),
            line
              ..strokeWidth = 1.6
              ..color = const Color(0xAAFFE3B0),
          )
          ..restore();
      case CardScene.wallet:
        // Waves, and coins falling in.
        for (var k = 0; k < 3; k++) {
          final path = Path()..moveTo(0, h);
          for (var x = 0.0; x <= w; x += 6) {
            path.lineTo(x, h - 26 - k * 12 - sin(x / 34 + k * 2) * 9);
          }
          path
            ..lineTo(w, h)
            ..close();
          canvas.drawPath(
            path,
            fill..color = const Color(0xFF3E8BFF).withValues(alpha: 0.14),
          );
        }
        // Low, clear of the ring of the goal.
        for (final (x, y, r) in [
          (w - 34, h - 30, 16.0),
          (w - 66, h - 18, 11.0),
        ]) {
          canvas
            ..drawCircle(Offset(x, y), r, fill..color = const Color(0xFFFFCB45))
            ..drawCircle(
              Offset(x, y),
              r * 0.62,
              line
                ..strokeWidth = 2
                ..color = const Color(0xFFB57F00),
            );
        }
    }
  }

  @override
  bool shouldRepaint(_Scene old) => old.scene != scene;
}

/// A ring that fills as things get done.
class ProgressRing extends StatelessWidget {
  const ProgressRing(
    this.value, {
    required this.child,
    this.size = 58,
    this.color = const Color(0xFF7CF0BD),
    super.key,
  });

  final double value;
  final double size;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0, 1).toDouble()),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, shown, _) => CustomPaint(
        painter: _Ring(shown, color),
        child: Center(child: child),
      ),
    ),
  );
}

class _Ring extends CustomPainter {
  const _Ring(this.value, this.color);

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(size.width * 0.06);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.11;
    canvas.drawArc(
      rect,
      0,
      2 * pi,
      false,
      paint..color = Colors.white.withValues(alpha: 0.2),
    );
    if (value > 0) {
      canvas.drawArc(
        rect,
        -pi / 2,
        2 * pi * value,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.value != value || old.color != color;
}
