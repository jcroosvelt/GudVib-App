import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../demo/demo_data.dart';
import '../../demo/demo_mode.dart';
import '../../features/account/avatars.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/chats/chats_controller.dart';
import '../../features/settings/preferences.dart';
import '../../features/stories/data/status_models.dart';
import '../../features/stories/presentation/status_actions.dart';
import '../../l10n/app_localizations.dart';
import 'avatar.dart';
import 'coming_soon.dart';
import 'status_preview.dart';
import 'status_viewer.dart';
import '../../features/official/official.dart';
import '../../features/official/official_statuses.dart';

/// Horizontal row: "My status", then the people and groups with an unseen
/// status. It heads both the conversations and the groups.
class StoryStrip extends ConsumerWidget {
  const StoryStrip({super.key});

  /// What to do with my circle once something is published.
  static Future<void> _mine(
    BuildContext context,
    WidgetRef ref,
    List<StatusPost> own,
  ) async {
    final l10n = AppLocalizations.of(context);
    final add = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: StatusPreview(own.last, radius: 20, unseen: true),
              title: Text(l10n.myStatus),
              onTap: () => Navigator.pop(sheet, false),
            ),
            ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: Text(l10n.newStatus),
              onTap: () => Navigator.pop(sheet, true),
            ),
          ],
        ),
      ),
    );
    if (add == null || !context.mounted) return;
    if (add) {
      await addStatus(context, ref);
    } else {
      viewMine(context, ref, own);
    }
  }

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
    final mine = l10n.myStatus;
    final auth = demo ? null : ref.watch(authProvider);
    final account = auth is SignedIn ? auth.account : null;
    final username = account?.username ?? '';
    final myName = account?.displayName ?? mine;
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

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(Spacing.s, 12, Spacing.s, Spacing.s),
      child: Row(
        children: [
          item(
            mine,
            Stack(
              children: [
                // What I published, as it looks; before that, my photo.
                if (own.isNotEmpty)
                  StatusPreview(own.last, unseen: true)
                else if (demo)
                  const Avatar(Demo.myName)
                else
                  PersonAvatar(username, myName),
                // A hint only: a target this small could not be aimed at.
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: ExcludeSemantics(
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: Color(0xFF12B5D6),
                      foregroundColor: Colors.white,
                      child: Icon(Icons.add, size: 17),
                    ),
                  ),
                ),
              ],
            ),
            () => demo
                ? comingSoon(context)
                : own.isEmpty
                ? addStatus(context, ref)
                : _mine(context, ref, own),
          ),
          for (final (i, entry) in official.indexed)
            item(
              officialName(entry.kind),
              Stack(
                children: [
                  OfficialAvatar(entry.kind, radius: 28, ring: entry.unseen),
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
