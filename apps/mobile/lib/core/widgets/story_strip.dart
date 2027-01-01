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
import 'status_preview.dart';
import 'status_viewer.dart';
import '../../features/official/official.dart';
import '../../features/official/official_statuses.dart';

/// Horizontal row of statuses to look at: mine once published, then those of
/// people and groups. It heads both the conversations and the groups. Statuses
/// are added from their own tab, and only there.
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
    final l10n = AppLocalizations.of(context);
    final official = officialStories(
      ref.watch(officialStatusesProvider).value ?? const [],
      ref.watch(seenOfficialProvider).value ?? const {},
    );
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

    if (!demo && own.isEmpty && others.isEmpty && official.isEmpty) {
      return const SizedBox.shrink();
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(Spacing.s, 12, Spacing.s, Spacing.s),
      child: Row(
        children: [
          if (own.isNotEmpty)
            item(
              l10n.myStatus,
              StatusPreview(own.last, unseen: true),
              () => viewMine(context, ref, own),
            ),
          for (final (i, entry) in official.indexed)
            item(
              entry.name,
              Stack(
                children: [
                  officialPreview(entry),
                  if (entry.kind != null)
                    const Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 9,
                        backgroundColor: Colors.white,
                        child: OfficialBadge(),
                      ),
                    ),
                ],
              ),
              () => viewOfficial(context, ref, official, start: i),
            ),
          for (final (i, stories) in others.indexed)
            item(
              stories.name,
              StatusPreview(stories.posts.last, unseen: stories.unseen),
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
