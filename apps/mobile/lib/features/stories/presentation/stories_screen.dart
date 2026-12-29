import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/premium_badge.dart';
import '../../../core/widgets/status_viewer.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../lives/presentation/live_demo.dart';
import '../../lives/presentation/live_section.dart';
import '../../preview/preview_screens.dart';
import 'my_stories.dart';

class StoriesScreen extends ConsumerWidget {
  const StoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(demoModeProvider)) return const RealStories();
    final scheme = Theme.of(context).colorScheme;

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

    LiveCard live(String name, String subject, bool video) => LiveCard(
      name: name,
      title: subject,
      video: video,
      avatar: Avatar(name, radius: 20),
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => DemoLive(name: name, title: subject, video: video),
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
        LiveStrip(
          onStart: () => startDemoLive(context),
          cards: [
            live('Jean Baptiste', 'Coucher de soleil', true),
            live('Sophia Joseph', 'On discute', false),
          ],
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
