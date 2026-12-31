// Movements of a text status. Nothing moves when the phone asks for reduced
// motion, and nothing flashes fast enough to be dangerous.
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'status_style.dart';

enum TextMotion {
  none('Aucune'),
  fade('Fondu'),
  zoom('Zoom'),
  slide('Glissé'),
  typing('Machine à écrire'),
  pulse('Pulsation'),
  rise('Montée'),
  descend('Descente'),
  side('Depuis la gauche'),
  breathe('Respiration'),
  tilt('Inclinaison'),
  bounce('Rebond', premium: true),
  swing('Balancier', premium: true),
  spin('Rotation', premium: true),
  flip('Bascule 3D', premium: true),
  shake('Secousse', premium: true),
  blink('Clignotant', premium: true),
  focus('Mise au point', premium: true),
  reveal('Balayage', premium: true),
  words('Mot par mot', premium: true),
  float('Flottant', premium: true),
  letterWave('Vague de lettres', premium: true),
  letterRain('Pluie de lettres', premium: true),
  letterBurst('Éclosion', premium: true),
  dominoes('Dominos', premium: true),
  cards('Cartes retournées', premium: true),
  gather('Rassemblement', premium: true),
  heartbeat('Battement de cœur', premium: true),
  elastic('Élastique', premium: true),
  fall('Chute et rebond', premium: true),
  shine('Reflet d’or', premium: true),
  aurora('Aurore', premium: true),
  rainbowFlow('Arc-en-ciel vivant', premium: true),
  sparkles('Étincelles', premium: true),
  confetti('Confettis', premium: true),
  hearts('Cœurs envolés', premium: true),
  snow('Neige', premium: true),
  fireworks('Feux d’artifice', premium: true),
  halo('Halo', premium: true),
  cinema('Cinéma', premium: true),
  orbit('Orbite', premium: true);

  const TextMotion(this.label, {this.premium = false});

  final String label;
  final bool premium;
}

class AnimatedStatusText extends StatefulWidget {
  const AnimatedStatusText(this.text, {super.key, required this.motion});

  /// The text in its font and effect; its words change while they appear.
  final StyledStatusText text;
  final TextMotion motion;

  @override
  State<AnimatedStatusText> createState() => _AnimatedStatusTextState();
}

class _AnimatedStatusTextState extends State<AnimatedStatusText>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  void _restart() {
    if (widget.motion == TextMotion.none ||
        MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
      _clock.value = 1;
    } else {
      _clock
        ..reset()
        ..repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  @override
  void didUpdateWidget(AnimatedStatusText old) {
    super.didUpdateWidget(old);
    if (old.motion != widget.motion) _restart();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Widget _partial(String words) => StyledStatusText(
    words,
    font: widget.text.font,
    effect: widget.text.effect,
    color: widget.text.color,
    size: widget.text.size,
  );

  /// The text letter by letter, lines still breaking between words. [move]
  /// gets each letter and its place among [count].
  Widget _letters(Widget Function(int i, int count, Widget letter) move) {
    final words = widget.text.text.split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    // Joined scripts cannot be cut into letters.
    if (RegExp(r'[\u0590-\u08FF\u0900-\u0DFF]').hasMatch(widget.text.text)) {
      return widget.text;
    }
    final count = words.fold(0, (sum, w) => sum + w.characters.length);
    var i = 0;
    return Semantics(
      label: widget.text.text,
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: widget.text.size * 0.28,
        children: [
          for (final word in words)
            Row(
              mainAxisSize: MainAxisSize.min,
              textDirection: TextDirection.ltr,
              children: [
                for (final c in word.characters) move(i++, count, _partial(c)),
              ],
            ),
        ],
      ),
    );
  }

  /// How far letter [i] of [count] is in its entrance, from 0 to 1.
  static double _turn(double time, int i, int count) {
    final start = count < 2 ? 0.0 : 0.45 * i / (count - 1);
    return ((time - start) / 0.25).clamp(0.0, 1.0);
  }

  Widget _painted(_Show show, double time, Widget child) => CustomPaint(
    foregroundPainter: _ParticlePainter(show, time, widget.text.color),
    child: Padding(padding: const EdgeInsets.all(36), child: child),
  );

  /// Colours sliding across the letters.
  Widget _flow(double time, List<Color> colors, Widget child) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (bounds) => LinearGradient(
      colors: colors,
      tileMode: TileMode.repeated,
      transform: _Slide(time),
    ).createShader(bounds),
    child: child,
  );

  Widget _frame(double time) {
    final text = widget.text;
    // Entrances take the first half, then the text rests.
    final enter = math.min(1.0, time * 2);
    final wave = math.sin(time * 2 * math.pi);
    final full = text.text;
    return switch (widget.motion) {
      TextMotion.none => text,
      TextMotion.fade => Opacity(opacity: enter, child: text),
      TextMotion.zoom => Transform.scale(
        scale: 0.3 + 0.7 * Curves.easeOutBack.transform(enter),
        child: text,
      ),
      TextMotion.slide => Transform.translate(
        offset: Offset(0, 160 * (1 - Curves.easeOut.transform(enter))),
        child: Opacity(opacity: enter, child: text),
      ),
      TextMotion.typing => _partial(
        full.characters.take((full.characters.length * enter).ceil()).string,
      ),
      TextMotion.pulse => Transform.scale(scale: 1 + 0.08 * wave, child: text),
      TextMotion.bounce => Transform.translate(
        offset: Offset(0, -40 * math.sin(time * 4 * math.pi).abs()),
        child: text,
      ),
      TextMotion.swing => Transform.rotate(angle: 0.12 * wave, child: text),
      TextMotion.spin => Transform.rotate(
        angle: 2 * math.pi * Curves.easeInOut.transform(enter),
        child: text,
      ),
      TextMotion.flip => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..rotateX(math.pi / 2 * (1 - Curves.easeOut.transform(enter))),
        child: text,
      ),
      TextMotion.shake => Transform.translate(
        offset: Offset(time < 0.3 ? 9 * math.sin(time * 40 * math.pi) : 0, 0),
        child: text,
      ),
      // Once per cycle: far below three flashes a second.
      TextMotion.blink => Opacity(opacity: time < 0.7 ? 1 : 0.15, child: text),
      TextMotion.focus => ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: 12 * (1 - enter),
          sigmaY: 12 * (1 - enter),
          tileMode: TileMode.decal,
        ),
        child: text,
      ),
      TextMotion.reveal => ClipRect(
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: math.max(0.01, enter),
          child: text,
        ),
      ),
      TextMotion.words => () {
        final words = full.split(' ');
        return _partial(words.take((words.length * enter).ceil()).join(' '));
      }(),
      TextMotion.float => Transform.translate(
        offset: Offset(10 * math.cos(time * 2 * math.pi), 14 * wave),
        child: text,
      ),
      TextMotion.rise => Transform.translate(
        offset: Offset(0, 40 * (1 - Curves.easeOut.transform(enter))),
        child: Opacity(opacity: enter, child: text),
      ),
      TextMotion.descend => Transform.translate(
        offset: Offset(0, -40 * (1 - Curves.easeOut.transform(enter))),
        child: Opacity(opacity: enter, child: text),
      ),
      TextMotion.side => Transform.translate(
        offset: Offset(-120 * (1 - Curves.easeOutCubic.transform(enter)), 0),
        child: Opacity(opacity: enter, child: text),
      ),
      TextMotion.breathe => Opacity(
        opacity: 0.78 + 0.22 * math.cos(time * 2 * math.pi),
        child: text,
      ),
      TextMotion.tilt => Transform.rotate(
        angle: -0.2 * (1 - Curves.easeOut.transform(enter)),
        child: Opacity(opacity: enter, child: text),
      ),
      TextMotion.letterWave => _letters(
        (i, n, letter) => Transform.translate(
          offset: Offset(0, 9 * math.sin(time * 2 * math.pi - i * 0.55)),
          child: letter,
        ),
      ),
      TextMotion.letterRain => _letters((i, n, letter) {
        final t = _turn(time, i, n);
        return Transform.translate(
          offset: Offset(0, -220 * (1 - Curves.bounceOut.transform(t))),
          child: Opacity(opacity: math.min(1, t * 3), child: letter),
        );
      }),
      TextMotion.letterBurst => _letters(
        (i, n, letter) => Transform.scale(
          scale: Curves.easeOutBack.transform(_turn(time, i, n)),
          child: letter,
        ),
      ),
      TextMotion.dominoes => _letters((i, n, letter) {
        final t = _turn(time, i, n);
        return Transform.rotate(
          alignment: Alignment.bottomLeft,
          angle: -math.pi / 2 * (1 - Curves.easeOutBack.transform(t)),
          child: Opacity(opacity: t, child: letter),
        );
      }),
      TextMotion.cards => _letters((i, n, letter) {
        final t = _turn(time, i, n);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.002)
            ..rotateY(math.pi / 2 * (1 - Curves.easeOut.transform(t))),
          child: Opacity(opacity: t == 0 ? 0 : 1, child: letter),
        );
      }),
      TextMotion.gather => _letters((i, n, letter) {
        final away = 1 - Curves.easeOutCubic.transform(enter);
        final angle = i * 2.4;
        return Transform.translate(
          offset: Offset(math.cos(angle), math.sin(angle)) * (190 * away),
          child: Transform.rotate(angle: away * angle, child: letter),
        );
      }),
      TextMotion.heartbeat => Transform.scale(
        scale: 1 + 0.16 * (_beat(time, 0.12) + 0.7 * _beat(time, 0.32)),
        child: text,
      ),
      TextMotion.elastic => Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(
          1 + 0.45 * (1 - Curves.elasticOut.transform(enter)),
          1 - 0.45 * (1 - Curves.elasticOut.transform(enter)),
          1,
        ),
        child: text,
      ),
      TextMotion.fall => Transform.translate(
        offset: Offset(0, -260 * (1 - Curves.bounceOut.transform(enter))),
        child: text,
      ),
      TextMotion.shine => _flow(time, [
        text.color,
        text.color,
        const Color(0xFFFFD95E),
        const Color(0xFFFFF7D6),
        const Color(0xFFFFD95E),
        text.color,
        text.color,
      ], text),
      TextMotion.aurora => _flow(time, const [
        Color(0xFF7CFFCB),
        Color(0xFF6FD3FF),
        Color(0xFFC79BFF),
        Color(0xFF7CFFCB),
      ], text),
      TextMotion.rainbowFlow => _flow(time, const [
        Color(0xFFFF5F6D),
        Color(0xFFFFC371),
        Color(0xFFF9F871),
        Color(0xFF5EF38C),
        Color(0xFF4FC3FF),
        Color(0xFFD16BFF),
        Color(0xFFFF5F6D),
      ], text),
      TextMotion.sparkles => _painted(_Show.sparkles, time, text),
      TextMotion.confetti => _painted(_Show.confetti, time, text),
      TextMotion.hearts => _painted(_Show.hearts, time, text),
      TextMotion.snow => _painted(_Show.snow, time, text),
      TextMotion.fireworks => _painted(_Show.fireworks, time, text),
      TextMotion.halo => _painted(_Show.halo, time, text),
      TextMotion.orbit => _painted(_Show.orbit, time, text),
      TextMotion.cinema => Transform.scale(
        scale: 1 + 1.4 * (1 - Curves.easeOutCubic.transform(enter)),
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: 16 * (1 - enter),
            sigmaY: 2 * (1 - enter),
            tileMode: TileMode.decal,
          ),
          child: Opacity(opacity: enter, child: text),
        ),
      ),
    };
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    builder: (context, _) => _frame(_clock.value),
  );
}

/// One beat of a heart, centred at [at] in the cycle.
double _beat(double time, double at) =>
    math.max(0, 1 - ((time - at).abs() / 0.09));

class _Slide extends GradientTransform {
  const _Slide(this.time);

  final double time;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * time, 0, 0);
}

enum _Show { sparkles, confetti, hearts, snow, fireworks, halo, orbit }

/// What is thrown around the words. Drawn from the clock alone, so a loop
/// closes on itself.
class _ParticlePainter extends CustomPainter {
  const _ParticlePainter(this.show, this.time, this.ink);

  final _Show show;
  final double time;
  final Color ink;

  static const _party = [
    Color(0xFFFF4D6D),
    Color(0xFFFFD23F),
    Color(0xFF3BF4A0),
    Color(0xFF3FA9FF),
    Color(0xFFB96BFF),
  ];

  /// A fixed number between 0 and 1 for [i].
  static double _fixed(int i, int salt) {
    final x = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  Path _star(Offset c, double r) => Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);

  Path _heart(Offset c, double r) => Path()
    ..moveTo(c.dx, c.dy + r)
    ..cubicTo(
      c.dx - r * 1.8,
      c.dy - r * 0.2,
      c.dx - r * 0.8,
      c.dy - r * 1.4,
      c.dx,
      c.dy - r * 0.45,
    )
    ..cubicTo(
      c.dx + r * 0.8,
      c.dy - r * 1.4,
      c.dx + r * 1.8,
      c.dy - r * 0.2,
      c.dx,
      c.dy + r,
    );

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint();
    switch (show) {
      case _Show.sparkles:
        for (var i = 0; i < 16; i++) {
          final life = (time * 2 + _fixed(i, 1)) % 1;
          final glow = math.sin(life * math.pi);
          paint.color = (i.isEven ? const Color(0xFFFFE27A) : ink).withValues(
            alpha: glow,
          );
          canvas.drawPath(
            _star(
              Offset(_fixed(i, 2) * w, _fixed(i, 3) * h),
              (5 + 9 * _fixed(i, 4)) * glow,
            ),
            paint,
          );
        }
      case _Show.confetti:
        for (var i = 0; i < 44; i++) {
          final y = ((time + _fixed(i, 1)) % 1) * (h + 120) - 60;
          final x = _fixed(i, 2) * w + 14 * math.sin(time * 2 * math.pi + i);
          paint.color = _party[i % _party.length];
          canvas
            ..save()
            ..translate(x, y)
            ..rotate(time * 2 * math.pi * (i.isEven ? 2 : -3) + i)
            ..drawRect(const Rect.fromLTWH(-4, -2, 8, 4), paint)
            ..restore();
        }
      case _Show.hearts:
        for (var i = 0; i < 14; i++) {
          final life = (time + _fixed(i, 1)) % 1;
          paint.color = const Color(0xFFFF4D7D)
              .withValues(alpha: math.sin(life * math.pi));
          canvas.drawPath(
            _heart(
              Offset(
                _fixed(i, 2) * w + 10 * math.sin(life * 3 * math.pi + i),
                h + 60 - life * (h + 120),
              ),
              6 + 8 * _fixed(i, 3),
            ),
            paint,
          );
        }
      case _Show.snow:
        for (var i = 0; i < 60; i++) {
          final y = ((time + _fixed(i, 1)) % 1) * (h + 100) - 50;
          paint.color = Colors.white.withValues(
            alpha: 0.4 + 0.55 * _fixed(i, 4),
          );
          canvas.drawCircle(
            Offset(_fixed(i, 2) * w + 12 * math.sin(time * 2 * math.pi + i), y),
            1.5 + 3 * _fixed(i, 3),
            paint,
          );
        }
      case _Show.fireworks:
        for (var burst = 0; burst < 3; burst++) {
          final life = (time + burst / 3) % 1;
          final centre = Offset(
            w * (0.18 + 0.32 * burst),
            burst == 1 ? -10 : h * 0.95,
          );
          paint.color = _party[burst * 2 % _party.length].withValues(
            alpha: (1 - life).clamp(0, 1),
          );
          final reach = 70 * Curves.easeOut.transform(life);
          for (var ray = 0; ray < 18; ray++) {
            final a = ray * math.pi / 9;
            final end = centre + Offset(math.cos(a), math.sin(a)) * reach;
            canvas
              ..drawCircle(end, 3.2 * (1 - life) + 0.8, paint)
              ..drawCircle(
                Offset.lerp(centre, end, 0.7)!,
                1.6 * (1 - life) + 0.4,
                paint,
              );
          }
        }
      case _Show.halo:
        final centre = size.center(Offset.zero);
        for (var ring = 0; ring < 3; ring++) {
          final life = (time + ring / 3) % 1;
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7 * (1 - life) + 1
            ..color = ink.withValues(alpha: 0.4 * (1 - life));
          canvas.drawOval(
            Rect.fromCenter(
              center: centre,
              width: w * (0.5 + 0.7 * life),
              height: h * (0.5 + 0.7 * life),
            ),
            paint,
          );
        }
      case _Show.orbit:
        final centre = size.center(Offset.zero);
        for (var i = 0; i < 3; i++) {
          for (var tail = 0; tail < 12; tail++) {
            final a = 2 * math.pi * (time + i / 3) - tail * 0.07;
            paint.color = _party[(i * 2 + 1) % _party.length].withValues(
              alpha: 1 - tail / 12,
            );
            canvas.drawCircle(
              centre + Offset(math.cos(a) * w / 2, math.sin(a) * h / 2),
              6 - tail * 0.4,
              paint,
            );
          }
        }
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) =>
      old.time != time || old.show != show || old.ink != ink;
}
