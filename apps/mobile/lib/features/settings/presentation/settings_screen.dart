import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget row(IconData icon, String label, [String? route]) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          route == null ? comingSoon(context) : context.push<void>(route),
    );

    return BrandScaffold(
      title: Text(l10n.menuSettings),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          const DemoBanner(),
          Card(
            margin: const EdgeInsets.all(Spacing.m),
            child: ListTile(
              leading: const Avatar(Demo.myName),
              title: Text(
                l10n.menuProfile,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(l10n.manageProfile),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.profile),
            ),
          ),
          row(Icons.person, l10n.account),
          row(Icons.lock, l10n.menuPrivacy),
          row(Icons.notifications, l10n.menuNotifications),
          row(Icons.contrast, l10n.appearance),
          row(Icons.language, l10n.language),
          row(Icons.sd_storage, l10n.menuStorage),
          row(Icons.devices, l10n.menuDevices),
          const Divider(),
          row(Icons.help, l10n.menuHelp),
          row(Icons.info, l10n.menuAbout, Routes.about),
        ],
      ),
    );
  }
}
