import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../demo/demo_data.dart';
import '../../l10n/app_localizations.dart';
import 'avatar.dart';
import 'coming_soon.dart';

/// Horizontal row: "My status", then the contacts with an unseen status.
class StoryStrip extends StatelessWidget {
  const StoryStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = AppLocalizations.of(context).myStatus;
    Widget item(String label, Widget avatar) => InkWell(
      borderRadius: BorderRadius.circular(Spacing.s),
      onTap: () => comingSoon(context),
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            SizedBox(height: 62, child: Center(child: avatar)),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.s,
        vertical: Spacing.s,
      ),
      child: Row(
        children: [
          item(
            mine,
            CircleAvatar(
              radius: 28,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              child: const Icon(Icons.add, size: 30),
            ),
          ),
          for (final name in Demo.contacts)
            item(name, Avatar(name, ring: true)),
        ],
      ),
    );
  }
}
