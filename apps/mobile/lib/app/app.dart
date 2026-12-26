import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../demo/demo_mode.dart';
import '../features/lock/lock_screen.dart';
import '../features/settings/language.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class GudVibApp extends ConsumerWidget {
  const GudVibApp({super.key, this.locale});

  /// Overrides the system language (tests).
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'GudVib',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      locale: locale ?? ref.watch(languageProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      // The Material delegates must come from material_ui, not from the
      // generated list (which targets the legacy flutter/material types).
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: ref.watch(routerProvider),
      builder: ref.watch(demoModeProvider)
          ? (context, child) => DemoFrame(child: child!)
          : (context, child) => LockGate(child: child!),
    );
  }
}
