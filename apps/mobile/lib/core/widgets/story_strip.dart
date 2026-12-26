import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../demo/demo_data.dart';
import '../../demo/demo_mode.dart';
import '../../features/chats/chats_controller.dart';
import '../../features/settings/preferences.dart';
import '../../features/stories/presentation/status_actions.dart';
import '../../l10n/app_localizations.dart';
import 'avatar.dart';
import 'coming_soon.dart';
import 'status_viewer.dart';

/// Horizontal row: "My status", then the people and groups with an unseen
/// status. It heads both the conversations and the groups.
class StoryStrip extends ConsumerWidget {
  const StoryStrip({super.key});

  static Widget _person(String name) => Avatar(name, ring: true);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(demoModeProvider);
    final state = demo ? null : ref.watch(chatsProvider);
    if (state != null && state.messaging == null) {
      return const SizedBox.shrink();
    }
    final muted = demo
        ? const <String>{}
        : ref.watch(preferencesProvider.select((p) => p.statusMuted.toSet()));
    final real = state == null ? null : sortStories(state);
    final others = [
      for (final s in real?.others ?? const <Stories>[])
        if (!muted.contains(s.key)) s,
    ];
    final own = real?.mine ?? const [];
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
            () => demo
                ? comingSoon(context)
                : own.isEmpty
                ? addStatus(context, ref)
                : viewMine(context, ref, own),
          ),
          if (own.isNotEmpty)
            item(
              AppLocalizations.of(context).newStatus,
              CircleAvatar(
                radius: 28,
                backgroundColor: scheme.surfaceContainerHighest,
                child: const Icon(Icons.add_circle_outline),
              ),
              () => addStatus(context, ref),
            ),
          for (final (i, stories) in others.indexed)
            item(
              stories.name,
              Avatar(
                stories.name,
                ring: stories.unseen,
                group: stories.group,
                photo: false,
                image: stories.chat?.photoBytes,
              ),
              () => viewStories(context, ref, others, start: i),
            ),
          if (demo)
            for (final name in Demo.statusNames.take(1))
              item(name, _person(name), () => openStatus(context, name)),
          if (demo)
            for (final group in Demo.groups.take(2))
              item(
                group.name,
                Avatar(group.name, ring: true, group: true),
                () => openStatus(context, group.name),
              ),
          if (demo)
            for (final name in Demo.statusNames.skip(1))
              item(name, _person(name), () => openStatus(context, name)),
        ],
      ),
    );
  }
}
