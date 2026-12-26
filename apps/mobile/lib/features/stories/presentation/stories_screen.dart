import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/premium_badge.dart';
import '../../../core/widgets/status_viewer.dart';
import '../../../demo/demo_data.dart';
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
    final scheme = Theme.of(context).colorScheme;
    const red = Color(0xFFD92D3A);

    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(18, Spacing.m, 18, Spacing.s),
      child: Text(
        text,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
    );

    Widget card(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );

    Widget live(String name, String subject, int viewers, bool video) =>
        Expanded(
          child: Material(
            color: Colors.transparent,
            child: Ink(
              height: 132,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF101A45), Color(0xFF0B45E6)],
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => comingSoon(context),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Avatar(name, radius: 18),
                          const Spacer(),
                          Badge(
                            backgroundColor: red,
                            largeSize: 20,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            label: Text(video ? 'VIDÉO' : 'AUDIO'),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        subject,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${name.split(' ').first} · $viewers en ligne',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.only(top: Spacing.m, bottom: Spacing.l),
      children: [
        card(
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            leading: const Avatar(Demo.myName),
            title: const Text(
              'Mon statut',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: const Text('Disparaît après 24 h'),
            trailing: IconButton.filled(
              tooltip: 'Nouveau statut',
              // The list tile would otherwise grey the sign out.
              style: IconButton.styleFrom(foregroundColor: scheme.onPrimary),
              icon: const Icon(Icons.add),
              onPressed: () =>
                  openPreview(context, const StoryComposerPreview()),
            ),
            onTap: () => openPreview(context, const StoryComposerPreview()),
          ),
        ),
        Row(
          children: [
            Expanded(child: title('En direct')),
            TextButton.icon(
              onPressed: () => openPreview(context, const LivePreview()),
              icon: const Icon(Icons.sensors),
              label: const Text('Lancer un direct'),
            ),
            const SizedBox(width: Spacing.s),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              live('Jean Baptiste', 'Coucher de soleil', 128, true),
              const SizedBox(width: 10),
              live('Sophia Joseph', 'On discute', 34, false),
            ],
          ),
        ),
        title('Statuts récents'),
        card(
          Column(
            children: [
              for (final status in demoStatuses)
                ListTile(
                  leading: Avatar(status.name, ring: true, group: status.group),
                  title: PremiumName(
                    status.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(status.ago),
                  onTap: () => openStatus(context, status.name),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
