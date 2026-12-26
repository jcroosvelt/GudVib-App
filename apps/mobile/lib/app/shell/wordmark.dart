import 'package:material_ui/material_ui.dart';

/// "GudVib". On the blue header both halves take [color]; elsewhere the second
/// half is highlighted, as in the logo.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Gud'),
          TextSpan(
            text: 'Vib',
            style: TextStyle(color: color ?? theme.colorScheme.primary),
          ),
        ],
      ),
      semanticsLabel: 'GudVib',
      style: theme.textTheme.titleLarge?.copyWith(
        color: color,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}
