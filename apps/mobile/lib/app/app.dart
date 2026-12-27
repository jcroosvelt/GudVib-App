import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../demo/demo_mode.dart';
import '../features/calls/data/calls_repository.dart';
import '../features/calls/presentation/call_screen.dart';
import '../features/lock/lock_screen.dart';
import '../features/settings/language.dart';
import '../features/settings/preferences.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class GudVibApp extends ConsumerWidget {
  const GudVibApp({super.key, this.locale});

  /// Overrides the system language (tests).
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider);
    final demo = ref.watch(demoModeProvider);
    final router = ref.watch(routerProvider);
    ref.listen(incomingCallProvider, (_, call) {
      if (call != null) ringIncoming(ref, router, call);
    });
    return MaterialApp.router(
      title: 'GudVib',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: prefs.themeMode,
      locale: locale ?? ref.watch(languageProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      // The Material delegates must come from material_ui, not from the
      // generated list (which targets the legacy flutter/material types).
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: router,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            boldText: media.boldText || prefs.boldText,
            disableAnimations: media.disableAnimations || prefs.reduceMotion,
          ),
          child: demo ? DemoFrame(child: child!) : LockGate(child: child!),
        );
      },
    );
  }
}
