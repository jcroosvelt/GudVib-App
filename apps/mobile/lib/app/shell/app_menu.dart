import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/avatar.dart';
import '../../core/widgets/coming_soon.dart';
import '../../demo/demo_data.dart';
import '../../demo/demo_mode.dart';
import '../../l10n/app_localizations.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import 'wordmark.dart';

typedef _Entry = ({IconData icon, String label, String? route});

/// Side menu. An entry without a route is shown disabled until its feature
/// exists: no button may pretend to work.
class AppMenu extends ConsumerWidget {
  const AppMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(demoModeProvider);
    final l10n = AppLocalizations.of(context);
    final entries = <_Entry>[
      (
        icon: Icons.account_circle,
        label: l10n.menuProfile,
        route: demo ? Routes.profile : null,
      ),
      (icon: Icons.lock, label: l10n.menuPrivacy, route: null),
      (
        icon: Icons.settings,
        label: l10n.menuSettings,
        route: demo ? Routes.settings : null,
      ),
      (icon: Icons.notifications, label: l10n.menuNotifications, route: null),
      (icon: Icons.shield, label: l10n.menuSecurity, route: null),
      (icon: Icons.devices, label: l10n.menuDevices, route: null),
      (icon: Icons.sd_storage, label: l10n.menuStorage, route: null),
      (icon: Icons.help, label: l10n.menuHelp, route: null),
      (icon: Icons.flag, label: l10n.menuReport, route: null),
      (icon: Icons.info, label: l10n.menuAbout, route: Routes.about),
    ];
    final danger = Theme.of(context).colorScheme.error.withValues(alpha: 0.6);

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Header(demo: demo),
          const SizedBox(height: Spacing.s),
          if (demo)
            Card(
              margin: const EdgeInsets.symmetric(horizontal: Spacing.m),
              color: Theme.of(context).colorScheme.primary,
              child: ListTile(
                iconColor: Theme.of(context).colorScheme.onPrimary,
                textColor: Theme.of(context).colorScheme.onPrimary,
                leading: const Icon(Icons.workspace_premium),
                title: Text(l10n.premium),
                subtitle: Text(l10n.premiumHint),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => comingSoon(context),
              ),
            ),
          for (final entry in entries)
            ListTile(
              leading: Icon(entry.icon),
              title: Text(entry.label),
              subtitle: entry.route == null ? Text(l10n.comingSoon) : null,
              enabled: entry.route != null,
              onTap: entry.route == null
                  ? null
                  : () {
                      Scaffold.of(context).closeDrawer();
                      context.push(entry.route!);
                    },
            ),
          const Divider(indent: Spacing.m, endIndent: Spacing.m),
          ListTile(
            leading: Icon(Icons.logout, color: danger),
            title: Text(l10n.menuSignOut, style: TextStyle(color: danger)),
            subtitle: Text(l10n.comingSoon),
            enabled: false,
          ),
        ],
      ),
    );
  }
}

/// Blue banner. The photo and name of the account will replace the logo once
/// sign-in exists.
class _Header extends StatelessWidget {
  const _Header({required this.demo});

  final bool demo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: brandGradient(theme.brightness),
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(Spacing.xl),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (demo)
                const Avatar(Demo.myName, radius: 40, online: true)
              else
                ClipOval(
                  child: Image.asset(
                    'assets/brand/icon.png',
                    width: 80,
                    height: 80,
                    excludeFromSemantics: true,
                  ),
                ),
              const SizedBox(height: Spacing.m),
              if (demo)
                Text(
                  Demo.myName,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                )
              else
                const Wordmark(color: Colors.white),
              Text(
                demo ? Demo.myUsername : AppLocalizations.of(context).tagline,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
