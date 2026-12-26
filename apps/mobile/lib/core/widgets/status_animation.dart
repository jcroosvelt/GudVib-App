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
  bounce('Rebond', premium: true),
  swing('Balancier', premium: true),
  spin('Rotation', premium: true),
  flip('Bascule 3D', premium: true),
  shake('Secousse', premium: true),
  blink('Clignotant', premium: true),
  focus('Mise au point', premium: true),
  reveal('Balayage', premium: true),
  words('Mot par mot', premium: true),
  float('Flottant', premium: true);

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
    };
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    builder: (context, _) => _frame(_clock.value),
  );
}
