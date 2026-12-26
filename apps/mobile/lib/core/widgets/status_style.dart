// Looks of a text status: backgrounds, fonts and text effects. The fonts are
// bundled, so no font service ever learns what is being written.
import 'package:material_ui/material_ui.dart';

const statusColors = <Color>[
  Color(0xFF0B45E6), // bleu
  Color(0xFF101A45), // nuit
  Color(0xFF29B6F6), // ciel
  Color(0xFF00897B), // turquoise
  Color(0xFF2E7D32), // vert
  Color(0xFFC0CA33), // citron
  Color(0xFFFFD600), // jaune
  Color(0xFFFB8C00), // orange
  Color(0xFFE53935), // rouge
  Color(0xFFD81B60), // rose
  Color(0xFF8E24AA), // violet
  Color(0xFF6D4C41), // marron
  Color(0xFF607D8B), // gris
  Color(0xFF000000), // noir
  Color(0xFFFFFFFF), // blanc
];

const statusGradients = <List<Color>>[
  [Color(0xFF0B45E6), Color(0xFF6A1B9A)],
  [Color(0xFFB4461B), Color(0xFF9C2750)],
  [Color(0xFF00766C), Color(0xFF0A31B8)],
  [Color(0xFFFF512F), Color(0xFFDD2476)],
  [Color(0xFF11998E), Color(0xFF38EF7D)],
  [Color(0xFF232526), Color(0xFF414345)],
  [Color(0xFFF7971E), Color(0xFFFFD200)],
  [Color(0xFF7F00FF), Color(0xFFE100FF)],
  [Color(0xFF2193B0), Color(0xFF6DD5ED)],
  [Color(0xFF0F2027), Color(0xFF2C5364)],
];

/// The first [freeFonts] are free, the others come with Premium.
const statusFonts = <(String, String?)>[
  ('Normal', null),
  ('Pacifico', 'Pacifico'),
  ('Lobster', 'Lobster'),
  ('Bebas', 'BebasNeue'),
  ('Anton', 'Anton'),
  ('Righteous', 'Righteous'),
  ('Marqueur', 'PermanentMarker'),
  ('Danse', 'DancingScript'),
  ('Satisfy', 'Satisfy'),
  ('Abril', 'AbrilFatface'),
  ('Pixel', 'PressStart2P'),
  ('Manuscrit', 'Caveat'),
  ('Élégant', 'GreatVibes'),
  ('Enseigne', 'Monoton'),
  ('BD', 'Bangers'),
];
const freeFonts = 5;

enum TextEffect {
  none('Aucun'),
  shadow('Ombre'),
  neon('Néon'),
  outline('Contour'),
  relief('3D'),
  echo('Écho'),
  highlight('Surligné'),
  rainbow('Arc-en-ciel'),
  gold('Doré'),
  glitch('Décalé'),
  wave('Vague');

  const TextEffect(this.label);

  final String label;
}

/// Black or white, whichever reads better on the background.
Color inkOn(List<Color> background) {
  final light =
      background.map((c) => c.computeLuminance()).reduce((a, b) => a + b) /
      background.length;
  return light > 0.4 ? Colors.black : Colors.white;
}

BoxDecoration statusBackground(List<Color> colors) => BoxDecoration(
  color: colors.length == 1 ? colors.single : null,
  gradient: colors.length == 1
      ? null
      : LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
);

class StyledStatusText extends StatelessWidget {
  const StyledStatusText(
    this.text, {
    super.key,
    this.font,
    this.effect = TextEffect.none,
    this.color = Colors.white,
    this.size = 32,
  });

  final String text;
  final String? font;
  final TextEffect effect;
  final Color color;
  final double size;

  Widget _text(TextStyle style) =>
      Text(text, textAlign: TextAlign.center, style: style);

  Widget _shaded(List<Color> colors, TextStyle style) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (bounds) =>
        LinearGradient(colors: colors).createShader(bounds),
    child: _text(style),
  );

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      color: color,
      fontSize: size,
      fontFamily: font,
      fontWeight: font == null ? FontWeight.w800 : FontWeight.w400,
      height: 1.3,
    );
    final contrast = color == Colors.white ? Colors.black : Colors.white;
    Shadow drop(Color c, double dx, double dy, [double blur = 0]) =>
        Shadow(color: c, offset: Offset(dx, dy), blurRadius: blur);
    Widget shadows(List<Shadow> list) => _text(base.copyWith(shadows: list));

    return switch (effect) {
      TextEffect.none => _text(base),
      TextEffect.shadow => shadows([drop(Colors.black54, 3, 4, 8)]),
      TextEffect.neon => shadows([
        for (final blur in const [6.0, 14.0, 28.0])
          drop(const Color(0xFF00E5FF), 0, 0, blur),
      ]),
      TextEffect.outline => Stack(
        alignment: Alignment.center,
        children: [
          // TextStyle refuses both a colour and a paint.
          _text(
            TextStyle(
              fontSize: size,
              fontFamily: font,
              fontWeight: base.fontWeight,
              height: 1.3,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 5
                ..color = contrast,
            ),
          ),
          ExcludeSemantics(child: _text(base)),
        ],
      ),
      TextEffect.relief => shadows([
        for (var i = 6; i > 0; i--)
          drop(const Color(0xFF5D4037), i.toDouble(), i.toDouble()),
      ]),
      TextEffect.echo => shadows([
        drop(color.withValues(alpha: 0.2), 0, 24),
        drop(color.withValues(alpha: 0.45), 0, 12),
      ]),
      TextEffect.highlight => _text(
        base.copyWith(color: contrast, backgroundColor: color),
      ),
      TextEffect.rainbow => _shaded(const [
        Color(0xFFFF5252),
        Color(0xFFFFD740),
        Color(0xFF69F0AE),
        Color(0xFF40C4FF),
        Color(0xFFE040FB),
      ], base),
      TextEffect.gold => _shaded(const [
        Color(0xFFFFF3B0),
        Color(0xFFD4A017),
        Color(0xFFFFE57F),
        Color(0xFFB8860B),
      ], base),
      TextEffect.glitch => shadows([
        drop(const Color(0xFFFF1744), -3, 0),
        drop(const Color(0xFF00E5FF), 3, 0),
      ]),
      TextEffect.wave => _text(
        base.copyWith(
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.wavy,
          decorationColor: color,
          decorationThickness: 1.5,
        ),
      ),
    };
  }
}
