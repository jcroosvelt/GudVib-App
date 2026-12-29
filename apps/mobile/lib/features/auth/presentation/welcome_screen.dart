import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/wallpaper.dart';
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
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? Colors.white : BrandColors.night;
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);

    return Scaffold(
      body: Wallpaper(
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
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Gud'),
                        TextSpan(
                          text: 'Vib',
                          style: TextStyle(
                            color: dark
                                ? const Color(0xFF6A45FF)
                                : const Color(0xFF4A24E6),
                          ),
                        ),
                      ],
                    ),
                    semanticsLabel: 'GudVib',
                    style: theme.textTheme.displayMedium?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: Spacing.s),
                  Text(l10n.tagline, style: muted, textAlign: TextAlign.center),
                  const SizedBox(height: Spacing.xl * 2),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: BrandColors.royal,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          theme.colorScheme.surfaceContainerHigh,
                      disabledForegroundColor:
                          theme.colorScheme.onSurfaceVariant,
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
                    style: muted,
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
                          AuthFailureReason.signupsClosed => l10n.signupsClosed,
                          AuthFailureReason.accountSuspended =>
                            l10n.accountSuspended,
                          _ => l10n.signInFailed,
                        },
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                  const SizedBox(height: Spacing.l),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: ink),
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
