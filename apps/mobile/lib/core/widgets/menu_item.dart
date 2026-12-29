import 'package:material_ui/material_ui.dart';

/// Menus stay narrow: their lines are short and their words small.
const menuWidth = BoxConstraints(minWidth: 168, maxWidth: 232);

/// One line of a menu: words only.
PopupMenuItem<T> menuItem<T>(T value, String label) => PopupMenuItem<T>(
  value: value,
  height: 42,
  padding: const EdgeInsets.symmetric(horizontal: 18),
  child: Text(label),
);
