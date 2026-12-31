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

/// The Premium backgrounds. Several colours each, painted by
/// [StatusBackdrop] with light, ribbons and sparks. A status keeps the index,
/// so their order stays.
const statusGradients = <List<Color>>[
  // Aurore boréale
  [Color(0xFF07122B), Color(0xFF0F4C75), Color(0xFF12B886), Color(0xFF5F2A91)],
  // Coucher de soleil
  [Color(0xFF2B0A3D), Color(0xFF93196A), Color(0xFFF4355E), Color(0xFFFF8A3D)],
  // Galaxie
  [Color(0xFF030014), Color(0xFF1C0C52), Color(0xFF5A1FA8), Color(0xFF0B1E6B)],
  // Lave
  [Color(0xFF160101), Color(0xFF7A0B0B), Color(0xFFE23A0B), Color(0xFF3A0303)],
  // Océan profond
  [Color(0xFF01101F), Color(0xFF03457A), Color(0xFF0391B8), Color(0xFF012A4A)],
  // Or noir
  [Color(0xFF0A0804), Color(0xFF3A2C08), Color(0xFF9A7617), Color(0xFF120D03)],
  // Holographique
  [Color(0xFFFFA6E0), Color(0xFFBFA2FF), Color(0xFF8FE3FF), Color(0xFFA9FFD6)],
  // Émeraude royale
  [Color(0xFF00130E), Color(0xFF045C45), Color(0xFF0E9F6E), Color(0xFF012A1F)],
  // Néon
  [Color(0xFF0D0221), Color(0xFF3A0CA3), Color(0xFFD6006E), Color(0xFF12002E)],
  // Nacre
  [Color(0xFFFFE8CC), Color(0xFFFFC2D4), Color(0xFFD5C7FF), Color(0xFFBDEBFF)],
  // Volcan rose
  [Color(0xFF1F0318), Color(0xFF6D0F4E), Color(0xFFC2185B), Color(0xFF300425)],
  // Nuit étoilée
  [Color(0xFF02040F), Color(0xFF0B1A3F), Color(0xFF1E3A8A), Color(0xFF050816)],
  // Jungle
  [Color(0xFF04130A), Color(0xFF14532D), Color(0xFF3F8F3A), Color(0xFF0A2912)],
  // Cerise noire
  [Color(0xFF17000A), Color(0xFF4C0519), Color(0xFF9F1239), Color(0xFF22010D)],
  // Cuivre
  [Color(0xFF1C0D05), Color(0xFF6B2D0F), Color(0xFFC2672E), Color(0xFF2B1206)],
  // Saphir
  [Color(0xFF020617), Color(0xFF0C2A7A), Color(0xFF2563EB), Color(0xFF071341)],
  // Améthyste
  [Color(0xFF12021F), Color(0xFF4A126B), Color(0xFF9333EA), Color(0xFF1E0533)],
  // Turquoise des Caraïbes
  [Color(0xFF022C2A), Color(0xFF0F766E), Color(0xFF06B6D4), Color(0xFF064E5B)],
  // Braise
  [Color(0xFF0B0503), Color(0xFF3B1105), Color(0xFFC2410C), Color(0xFF140704)],
  // Minuit violet
  [Color(0xFF070318), Color(0xFF251A5E), Color(0xFF4338CA), Color(0xFF0D0730)],
  // Platine
  [Color(0xFF121417), Color(0xFF3A4048), Color(0xFF8A929E), Color(0xFF16181C)],
  // Flamant
  [Color(0xFF3B0723), Color(0xFFBE185D), Color(0xFFFB7185), Color(0xFF7A1040)],
  // Abysses
  [Color(0xFF000507), Color(0xFF022F3A), Color(0xFF0E7490), Color(0xFF00131A)],
  // Bonbon
  [Color(0xFFFFD1EC), Color(0xFFFFC3A0), Color(0xFFFFF3A8), Color(0xFFC3F0FF)],
  // Menthe glacée
  [Color(0xFFD9FFF0), Color(0xFFB5F5EC), Color(0xFFBFDFFF), Color(0xFFE8D9FF)],
  // Lever de soleil
  [Color(0xFFFFF0B3), Color(0xFFFFC48A), Color(0xFFFF9BA8), Color(0xFFC9B1FF)],
];

/// The lights thrown over each of [statusGradients], in the same order.
const _glows = <List<Color>>[
  [Color(0xFF3CFFB4), Color(0xFF8A5CFF), Color(0xFF19C3FF)],
  [Color(0xFFFFC24A), Color(0xFFFF2E88), Color(0xFF7B2FF7)],
  [Color(0xFFD84BFF), Color(0xFF3D7BFF), Color(0xFFFF5FA2)],
  [Color(0xFFFFB300), Color(0xFFFF4D00), Color(0xFFB00020)],
  [Color(0xFF35F0D0), Color(0xFF1E90FF), Color(0xFF00B4D8)],
  [Color(0xFFFFE9A3), Color(0xFFE0B23A), Color(0xFF8C6410)],
  [Color(0xFFFFF59D), Color(0xFFFF80DB), Color(0xFF80F7FF)],
  [Color(0xFF6EF7B5), Color(0xFFD9C46A), Color(0xFF00C2A8)],
  [Color(0xFF00F5D4), Color(0xFFFF00A0), Color(0xFF7B2CFF)],
  [Color(0xFFFFFFFF), Color(0xFFFF9EC4), Color(0xFF9FD8FF)],
  [Color(0xFFFF8A80), Color(0xFFFF4081), Color(0xFFFFD180)],
  [Color(0xFF93C5FD), Color(0xFFFDE68A), Color(0xFF6366F1)],
  [Color(0xFFBEF264), Color(0xFF34D399), Color(0xFFFACC15)],
  [Color(0xFFFB7185), Color(0xFFF472B6), Color(0xFFFBBF24)],
  [Color(0xFFFDBA74), Color(0xFFFFE4C4), Color(0xFFEA580C)],
  [Color(0xFF60A5FA), Color(0xFF22D3EE), Color(0xFFA78BFA)],
  [Color(0xFFE879F9), Color(0xFFC4B5FD), Color(0xFFF0ABFC)],
  [Color(0xFF99F6E4), Color(0xFFFDE047), Color(0xFF38BDF8)],
  [Color(0xFFFB923C), Color(0xFFFACC15), Color(0xFFDC2626)],
  [Color(0xFF818CF8), Color(0xFFF472B6), Color(0xFF34D399)],
  [Color(0xFFFFFFFF), Color(0xFFCBD5E1), Color(0xFF94A3B8)],
  [Color(0xFFFED7AA), Color(0xFFF9A8D4), Color(0xFFFDBA74)],
  [Color(0xFF5EEAD4), Color(0xFF22D3EE), Color(0xFFA5F3FC)],
  [Color(0xFFFF9EC4), Color(0xFFFFFFFF), Color(0xFFB8A9FF)],
  [Color(0xFFFFFFFF), Color(0xFF6EE7B7), Color(0xFF93C5FD)],
  [Color(0xFFFFFFFF), Color(0xFFFDE047), Color(0xFFFB923C)],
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

/// The background of a status, behind [child]: one flat colour, or one of
/// the Premium scenes.
class StatusBackdrop extends StatelessWidget {
  const StatusBackdrop(this.colors, {super.key, this.child});

  final List<Color> colors;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (colors.length == 1) {
      return ColoredBox(color: colors.single, child: child);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: CustomPaint(painter: _ScenePainter(colors), child: child),
    );
  }
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.colors);

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final found = statusGradients.indexWhere((g) => g.first == colors.first);
    final index = found < 0 ? 0 : found;
    final glows = _glows[index];
    final side = size.shortestSide;
    // The same picture every time, on every device.
    var seed = 7919 * (index + 3);
    double next() {
      seed = (seed * 48271) % 2147483647;
      return seed / 2147483647;
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    const places = [Offset(0.85, 0.12), Offset(0.08, 0.62), Offset(0.78, 0.92)];
    for (final (i, place) in places.indexed) {
      final centre = Offset(place.dx * size.width, place.dy * size.height);
      final radius = side * (0.55 + 0.15 * next());
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              glows[i].withValues(alpha: 0.55),
              glows[i].withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }
    // Each scene has its own finish: rings of light, rays, or ribbons.
    if (index % 3 == 1) {
      for (var i = 0; i < 16; i++) {
        final centre = Offset(next() * size.width, next() * size.height);
        final r = side * (0.03 + 0.1 * next());
        canvas
          ..drawCircle(
            centre,
            r,
            Paint()..color = glows[i % 3].withValues(alpha: 0.14),
          )
          ..drawCircle(
            centre,
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = side * 0.003
              ..color = Colors.white.withValues(alpha: 0.28),
          );
      }
    }
    if (index % 3 == 2) {
      final from = Offset(size.width * next(), -side * 0.1);
      for (var i = 0; i < 7; i++) {
        final at = size.width * (i / 6) + side * 0.2 * (next() - 0.5);
        canvas.drawPath(
          Path()
            ..moveTo(from.dx, from.dy)
            ..lineTo(at - side * 0.07, size.height * 1.1)
            ..lineTo(at + side * 0.07, size.height * 1.1)
            ..close(),
          Paint()
            ..color = glows[i % 3].withValues(alpha: 0.13)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.02),
        );
      }
    }
    // Two ribbons of light across the card.
    for (var i = 0; index % 3 == 0 && i < 2; i++) {
      final y = size.height * (i == 0 ? 0.24 : 0.78);
      final swing = size.height * (0.1 + 0.08 * next());
      final ribbon = Path()
        ..moveTo(-side * 0.2, y + swing)
        ..cubicTo(
          size.width * 0.3,
          y - swing * 1.6,
          size.width * 0.65,
          y + swing * 1.6,
          size.width + side * 0.2,
          y - swing,
        );
      for (final (width, alpha) in const [(0.16, 0.12), (0.04, 0.2)]) {
        canvas.drawPath(
          ribbon,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = side * width
            ..color = glows[i].withValues(alpha: alpha)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.025),
        );
      }
      canvas.drawPath(
        ribbon,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = side * 0.004
          ..color = Colors.white.withValues(alpha: 0.3),
      );
    }
    // Sparks, kept away from the middle where the words are.
    final spark = Paint()..color = Colors.white;
    for (var i = 0; i < 46; i++) {
      final x = next() * size.width;
      var y = next() * size.height;
      if ((y / size.height - 0.5).abs() < 0.16) y = y * 0.5;
      final r = side * (0.002 + 0.004 * next());
      spark.color = (i.isEven ? Colors.white : glows[0]).withValues(
        alpha: 0.35 + 0.6 * next(),
      );
      if (i < 9) {
        final long = r * 5;
        canvas.drawPath(
          Path()
            ..moveTo(x, y - long)
            ..quadraticBezierTo(x, y, x + long, y)
            ..quadraticBezierTo(x, y, x, y + long)
            ..quadraticBezierTo(x, y, x - long, y)
            ..quadraticBezierTo(x, y, x, y - long),
          spark,
        );
      } else {
        canvas.drawCircle(Offset(x, y), r, spark);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.colors != colors;
}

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
