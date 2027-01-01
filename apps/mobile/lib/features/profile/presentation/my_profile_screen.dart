import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/account_repository.dart';
import '../../account/avatars.dart';
import '../../account/person_facts.dart';
import '../../account/personal_details.dart';
import '../../auth/auth_controller.dart';
import 'cover_wave.dart';

/// My profile, as in the mock-up: cover, photo, name, then what I filled in.
class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    if (auth is! SignedIn) return const Scaffold();
    final account = auth.account;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 14);
    final details = ref.watch(detailsProvider).value ?? const Details();
    final birth = DateTime.tryParse(details.birthDate);
    final rows = [
      (Icons.badge_outlined, '${details.firstName} ${details.lastName}'.trim()),
      (Icons.location_on_outlined, details.city),
      (
        Icons.cake_outlined,
        birth == null
            ? ''
            : MaterialLocalizations.of(context).formatFullDate(birth),
      ),
      (Icons.mail_outline, details.contactEmail),
      (
        Icons.favorite_outline,
        details.situation.isEmpty ? '' : situationName(l10n, details.situation),
      ),
    ].where((row) => row.$2.isNotEmpty).toList();

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          SizedBox(
            height: 260,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 205,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: brandGradient(theme.brightness),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 155,
                  height: 52,
                  child: CustomPaint(painter: CoverWave(scheme.surface)),
                ),
                const Positioned(
                  left: Spacing.s,
                  top: Spacing.s,
                  child: SafeArea(child: BackButton(color: Colors.white)),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Center(
                    child: Stack(
                      children: [
                        Semantics(
                          button: true,
                          label: l10n.changePhoto,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () =>
                                changeAvatar(context, ref, account.username),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: scheme.surface,
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: PersonAvatar(
                                  account.username,
                                  account.displayName,
                                  radius: 66,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: IconButton.filled(
                            tooltip: l10n.changePhoto,
                            icon: const Icon(Icons.photo_camera, size: 20),
                            onPressed: () =>
                                changeAvatar(context, ref, account.username),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            account.displayName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
          ),
          Text(
            '@${account.username}',
            textAlign: TextAlign.center,
            style: muted,
          ),
          if (account.bio != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(40, 12, 40, 0),
              child: Text(account.bio!, textAlign: TextAlign.center),
            ),
          const SizedBox(height: 12),
          LikePill(count: ref.watch(myLikesProvider).value ?? 0, liked: true),
          Padding(
            padding: const EdgeInsets.all(20),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onPressed: () => context.push(Routes.editProfile),
              icon: const Icon(Icons.edit),
              label: Text(l10n.editProfile),
            ),
          ),
          // Shown once filled in; typed under « Compte ».
          if (rows.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.m),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.personalInfo,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      for (final (icon, text) in rows)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Row(
                            children: [
                              Icon(icon, size: 20, color: scheme.primary),
                              const SizedBox(width: 12),
                              Expanded(child: Text(text)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
