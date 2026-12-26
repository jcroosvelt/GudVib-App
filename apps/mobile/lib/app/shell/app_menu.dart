import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import 'wordmark.dart';

/// Side menu. An entry without a route is shown disabled until its feature
/// exists: no button may pretend to work.
class AppMenu extends StatelessWidget {
  const AppMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entries = <({IconData icon, String label, String? route})>[
      (icon: Icons.person_outline, label: l10n.menuProfile, route: null),
      (icon: Icons.settings_outlined, label: l10n.menuSettings, route: null),
      (icon: Icons.lock_outline, label: l10n.menuPrivacy, route: null),
      (icon: Icons.shield_outlined, label: l10n.menuSecurity, route: null),
      (icon: Icons.devices_outlined, label: l10n.menuDevices, route: null),
      (
        icon: Icons.notifications_none,
        label: l10n.menuNotifications,
        route: null,
      ),
      (icon: Icons.sd_storage_outlined, label: l10n.menuStorage, route: null),
      (icon: Icons.help_outline, label: l10n.menuHelp, route: null),
      (icon: Icons.flag_outlined, label: l10n.menuReport, route: null),
      (icon: Icons.info_outline, label: l10n.menuAbout, route: Routes.about),
      (icon: Icons.logout, label: l10n.menuSignOut, route: null),
    ];

    return Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Spacing.s),
                    child: Image.asset(
                      'assets/brand/icon.png',
                      width: 48,
                      height: 48,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(width: Spacing.m),
                  const Wordmark(),
                ],
              ),
            ),
            const Divider(),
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
          ],
        ),
      ),
    );
  }
}
