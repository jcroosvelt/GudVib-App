import 'package:material_ui/material_ui.dart';

/// The colours a name may take in groups; 0 is the usual one. Each is chosen
/// to be read on a light bubble as on a dark one.
const _colours = <(Color, Color)>[
  (Color(0xFFC0392B), Color(0xFFFF8A80)),
  (Color(0xFFB35900), Color(0xFFFFB266)),
  (Color(0xFF2E7D32), Color(0xFF81C784)),
  (Color(0xFF00796B), Color(0xFF4DD0C0)),
  (Color(0xFF6A1B9A), Color(0xFFCE93D8)),
  (Color(0xFFAD1457), Color(0xFFF48FB1)),
  (Color(0xFF6D4C41), Color(0xFFD7B8A8)),
];

/// How many there are, the usual one included.
final nameColorCount = _colours.length + 1;

Color nameColor(BuildContext context, int? choice) {
  final scheme = Theme.of(context).colorScheme;
  if (choice == null || choice < 1 || choice > _colours.length) {
    return scheme.primary;
  }
  final (light, dark) = _colours[choice - 1];
  return scheme.brightness == Brightness.dark ? dark : light;
}
