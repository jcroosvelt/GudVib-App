import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/shell/wordmark.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../auth_controller.dart';
import '../data/auth_repository.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(authProvider);
    final failure = state is SignedOut ? state.failure : null;
    final loading = state is AuthLoading;
    final notConfigured = failure == AuthFailureReason.notConfigured;
    const white = TextStyle(color: Colors.white);

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: brandGradient(theme.brightness)),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Column(
                children: [
                  const SizedBox(height: Spacing.l),
                  Image.asset(
                    'assets/brand/mark.png',
                    width: 144,
                    height: 144,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(height: Spacing.l),
                  const Wordmark(color: Colors.white),
                  const SizedBox(height: Spacing.s),
                  Text(l10n.tagline, style: white, textAlign: TextAlign.center),
                  const SizedBox(height: Spacing.xl * 2),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: BrandColors.night,
                      disabledBackgroundColor: Colors.white70,
                      disabledForegroundColor: BrandColors.night,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: loading || notConfigured
                        ? null
                        : ref.read(authProvider.notifier).signIn,
                    icon: loading
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.account_circle),
                    label: Text(l10n.continueWithGoogle),
                  ),
                  const SizedBox(height: Spacing.m),
                  Text(
                    l10n.noPhoneNumber,
                    style: white,
                    textAlign: TextAlign.center,
                  ),
                  if (failure != null) ...[
                    const SizedBox(height: Spacing.m),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        switch (failure) {
                          AuthFailureReason.notConfigured =>
                            l10n.signInNotConfigured,
                          AuthFailureReason.offline => l10n.serverOffline,
                          _ => l10n.signInFailed,
                        },
                        style: white.copyWith(fontWeight: FontWeight.w700),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                  const SizedBox(height: Spacing.l),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    onPressed: () => context.push(Routes.about),
                    child: Text(l10n.menuAbout),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
