import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/premium_badge.dart';
import '../../../core/widgets/status_viewer.dart';
import '../../../core/widgets/story_strip.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';
import '../../preview/preview_screens.dart';

class StoriesScreen extends ConsumerWidget {
  const StoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!ref.watch(demoModeProvider)) {
      return EmptyState(
        icon: Icons.play_circle_outline,
        title: l10n.storiesEmptyTitle,
        body: l10n.storiesEmptyBody,
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      children: [
        const StoryStrip(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      openPreview(context, const StoryComposerPreview()),
                  icon: const Icon(Icons.add),
                  label: const Text('Statut'),
                ),
              ),
              const SizedBox(width: Spacing.s),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => openPreview(context, const LivePreview()),
                  icon: const Icon(Icons.sensors),
                  label: const Text('Direct'),
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(Spacing.m, Spacing.m, Spacing.m, 4),
          child: Text(
            'Directs',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        for (final (name, title, viewers, video) in const [
          ('Jean Baptiste', 'Coucher de soleil', 128, true),
          ('Sophia Joseph', 'On discute', 34, false),
        ])
          ListTile(
            leading: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD92D3A), width: 2.5),
              ),
              child: Avatar(name),
            ),
            title: PremiumName(
              name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text('$title · $viewers en ligne'),
            trailing: Badge(
              backgroundColor: const Color(0xFFD92D3A),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              largeSize: 22,
              label: Text(video ? 'VIDÉO' : 'AUDIO'),
            ),
            onTap: () => comingSoon(context),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(Spacing.m, Spacing.s, Spacing.m, 0),
          child: Text(
            'Statuts récents',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        for (final (name, ago) in const [
          ('Marie Dérilus', 'il y a 45 min'),
          ('Jean Baptiste', 'il y a 2 h'),
          ('Sophia Joseph', 'il y a 5 h'),
        ])
          ListTile(
            leading: Avatar(name, ring: true),
            title: PremiumName(
              name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(ago),
            onTap: () => openStatus(context, name),
          ),
      ],
    );
  }
}
