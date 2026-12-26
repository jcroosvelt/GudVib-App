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
          ),
          for (final name in Demo.statusNames)
            item(name, Avatar(name, ring: true)),
        ],
      ),
    );
  }
}
