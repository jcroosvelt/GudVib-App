import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/network/net_client.dart';
import '../demo/demo_mode.dart';
import '../features/people/nearby_sync.dart';
import '../features/backup/copy_sync.dart';
import '../features/calls/data/calls_repository.dart';
import '../features/calls/presentation/call_screen.dart';
import '../features/lock/lock_screen.dart';
import '../features/notifications/in_app_alerts.dart';
import '../features/notifications/push_sync.dart';
import '../features/settings/language.dart';
import '../features/settings/preferences.dart';
import '../features/share/share_sync.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';
import 'theme/app_theme.dart';

/// Lets an alert show over whichever screen is open.
final _messenger = GlobalKey<ScaffoldMessengerState>();

class GudVibApp extends ConsumerWidget {
  const GudVibApp({super.key, this.locale});

  /// Overrides the system language (tests).
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider);
    proxyAddress = prefs.proxy;
    accent = accents[prefs.accent.clamp(0, accents.length - 1)];
    final demo = ref.watch(demoModeProvider);
    final router = ref.watch(routerProvider);
    ref.listen(incomingCallProvider, (_, call) {
      if (call != null) ringIncoming(ref, router, call);
    });
    return MaterialApp.router(
      title: 'GudVib',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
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
      scaffoldMessengerKey: _messenger,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            boldText: media.boldText || prefs.boldText,
            disableAnimations: media.disableAnimations || prefs.reduceMotion,
          ),
          child: demo
              ? DemoFrame(child: child!)
              : LockGate(
                  child: PushSync(
                    router: router,
                    child: ShareSync(
                      router: router,
                      child: CopySync(
                        router: router,
                        child: NearbySync(
                          router: router,
                          child: InAppAlerts(
                            messenger: _messenger,
                            router: router,
                            child: child!,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
