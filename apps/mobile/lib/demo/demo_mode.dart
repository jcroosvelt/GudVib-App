import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme/app_theme.dart';
import '../l10n/app_localizations.dart';

/// Off unless asked for at build time, so that a normal build never shows
/// fictitious content.
final demoModeProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('GUDVIB_DEMO'),
);

class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.m,
          vertical: Spacing.s / 2,
        ),
        child: Text(
          AppLocalizations.of(context).demoBanner,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: scheme.onPrimaryContainer),
        ),
      ),
    );
  }
}
