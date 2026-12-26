import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme/app_theme.dart';
import '../l10n/app_localizations.dart';

/// Off unless asked for at build time, so that a normal build never shows
/// fictitious content.
final demoModeProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('GUDVIB_DEMO'),
);

/// Thin strip under every screen: it labels the demo without altering the
/// design of the screens themselves.
class DemoFrame extends StatelessWidget {
  const DemoFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: child),
        Material(
          color: BrandColors.night,
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              child: Text(
                AppLocalizations.of(context).demoBanner,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
