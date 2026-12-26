import 'package:material_ui/material_ui.dart';

/// "GudVib" in the two colours of the logo.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Gud'),
          TextSpan(
            text: 'Vib',
            style: TextStyle(color: theme.colorScheme.primary),
          ),
        ],
      ),
      semanticsLabel: 'GudVib',
      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
    );
  }
}
