import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../demo/demo_data.dart';
import '../../l10n/app_localizations.dart';
import 'avatar.dart';
import 'coming_soon.dart';
import 'status_viewer.dart';

/// Horizontal row: "My status", then the people and groups with an unseen
/// status. It heads both the conversations and the groups.
class StoryStrip extends StatelessWidget {
  const StoryStrip({super.key});

  static Widget _person(String name) => Avatar(name, ring: true);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = AppLocalizations.of(context).myStatus;
    Widget item(String label, Widget avatar, VoidCallback open) => InkWell(
      borderRadius: BorderRadius.circular(Spacing.s),
      onTap: open,
      child: SizedBox(
        width: 74,
        child: Column(
          children: [
            SizedBox(height: 66, child: Center(child: avatar)),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(Spacing.s, 12, Spacing.s, Spacing.s),
      child: Row(
        children: [
          item(
            mine,
            Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFBFE0FF),
                  ),
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    child: const Icon(Icons.add, size: 30),
                  ),
                ),
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                    radius: 9,
                    backgroundColor: Color(0xFF12B5D6),
                    foregroundColor: Colors.white,
                    child: Icon(Icons.add, size: 15),
                  ),
                ),
              ],
            ),
            () => comingSoon(context),
          ),
          for (final name in Demo.statusNames.take(1))
            item(name, _person(name), () => openStatus(context, name)),
          for (final group in Demo.groups.take(2))
            item(
              group.name,
              Avatar(group.name, ring: true, group: true),
              () => openStatus(context, group.name, group: true),
            ),
          for (final name in Demo.statusNames.skip(1))
            item(name, _person(name), () => openStatus(context, name)),
        ],
      ),
    );
  }
}
