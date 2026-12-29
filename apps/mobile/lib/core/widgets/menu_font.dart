import 'package:material_ui/material_ui.dart';

/// Menus and settings are set in Poppins, rounder than the system font.
class MenuFont extends StatelessWidget {
  const MenuFont({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Poppins'),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontFamily: 'Poppins'),
        child: child,
      ),
    );
  }
}
