import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );

    return BrandScaffold(
      title: Text(l10n.menuProfile),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Spacing.l),
        children: [
          const DemoBanner(),
          const SizedBox(height: Spacing.l),
          const Center(child: Avatar(Demo.myName, radius: 56)),
          const SizedBox(height: Spacing.m),
          Text(
            Demo.myName,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const Text(Demo.myUsername, textAlign: TextAlign.center),
          const Padding(
            padding: EdgeInsets.all(Spacing.m),
            child: Text(Demo.myBio, textAlign: TextAlign.center),
          ),
          Row(
            children: [
              stat('2,4 k', l10n.followers),
              stat('586', l10n.following),
              stat('124', l10n.friends),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: FilledButton.tonalIcon(
              onPressed: () => comingSoon(context),
              icon: const Icon(Icons.edit),
              label: Text(l10n.editProfile),
            ),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.location_on),
            title: Text('Jacmel, Haïti'),
          ),
          ListTile(
            leading: const Icon(Icons.event),
            title: Text(l10n.memberSince),
          ),
        ],
      ),
    );
  }
}
