// The statuses tab, outside the demo.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/status_preview.dart';
import '../../../l10n/app_localizations.dart';
import '../../scheduled/schedule_ui.dart';
import '../../scheduled/scheduled.dart';
import '../../account/avatars.dart';
import '../../auth/auth_controller.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/messaging.dart';
import '../../chats/presentation/encryption_repair.dart';
import '../../lives/presentation/live_section.dart';
import '../../settings/preferences.dart';
import 'status_actions.dart';
import '../../official/official.dart';
import '../../official/official_statuses.dart';

class RealStories extends ConsumerWidget {
  const RealStories({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(chatsProvider);
    if (state.messaging == null) {
      return state.loading
          ? const Center(child: CircularProgressIndicator())
          : EmptyState(
              icon: Icons.play_circle_outline,
              title: l10n.storiesEmptyTitle,
              body: state.failure == null
                  ? encryptionProblemText(l10n, state.problem)
                  : l10n.storiesEmptyBody,
            );
    }
    final (:mine, :others) = sortStories(state);
    final auth = ref.watch(authProvider);
    final myName = auth is SignedIn ? auth.account.displayName : l10n.myStatus;
    final myUsername = auth is SignedIn ? auth.account.username : '';
    final muted = ref.watch(
      preferencesProvider.select((p) => p.statusMuted.toSet()),
    );
    final recent = [
      for (final s in others)
        if (s.unseen && !muted.contains(s.key)) s,
    ];
    final seen = [
      for (final s in others)
        if (!s.unseen && !muted.contains(s.key)) s,
    ];
    final hidden = [
      for (final s in others)
        if (muted.contains(s.key)) s,
    ];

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

    Future<void> setMuted(String key, bool on) async {
      final prefs = ref.read(preferencesProvider);
      await ref
          .read(preferencesProvider.notifier)
          .change(
            prefs.copyWith(
              statusMuted: [
                ...prefs.statusMuted.where((k) => k != key),
                if (on) key,
              ],
            ),
          );
    }

    /// Opens [group], and goes on with those listed after it.
    Widget rows(List<Stories> group, {bool muted = false}) => card(
      Column(
        children: [
          for (final (i, stories) in group.indexed)
            ListTile(
              leading: StatusPreview(
                stories.posts.last,
                radius: 24,
                unseen: stories.unseen,
              ),
              title: Text(
                stories.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(ago(l10n, stories.last)),
              trailing: IconButton(
                tooltip: muted ? l10n.unmuteStatuses : l10n.muteStatuses,
                icon: Icon(
                  muted
                      ? Icons.notifications_off
                      : Icons.notifications_off_outlined,
                ),
                onPressed: () => setMuted(stories.key, !muted),
              ),
              onTap: () => viewStories(context, ref, group, start: i),
            ),
        ],
      ),
    );

    final views = {for (final post in mine) ...post.viewers.keys}.length;
    final sending = mine.any(
      (post) => state.messaging?.uploading(post.id) ?? false,
    );
    final seenOfficial = ref.watch(seenOfficialProvider).value ?? const {};
    final official = officialStories(
      ref.watch(officialStatusesProvider).value ?? const [],
      seenOfficial,
    );
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.only(top: Spacing.m, bottom: 88),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: Spacing.m),
              child: ScheduledBar(ScheduledKind.status, null),
            ),
            card(
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                leading: mine.isEmpty
                    ? PersonAvatar(myUsername, myName)
                    : Stack(
                        alignment: Alignment.center,
                        children: [
                          StatusPreview(mine.last, radius: 24, unseen: true),
                          // It uploads here while one does something else.
                          if (sending)
                            const SizedBox.square(
                              dimension: 52,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            ),
                        ],
                      ),
                title: Text(
                  l10n.myStatus,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  mine.isEmpty
                      ? l10n.statusLasts
                      : sending
                      ? l10n.statusSending
                      : mine.any((post) => post.waiting)
                      ? l10n.tickWaiting
                      : '${l10n.statusCount(mine.length)} · '
                            '${l10n.seenBy(views)}',
                ),
                trailing: IconButton.filled(
                  tooltip: l10n.newStatus,
                  style: IconButton.styleFrom(
                    foregroundColor: scheme.onPrimary,
                  ),
                  icon: const Icon(Icons.add),
                  onPressed: () => addStatus(context, ref),
                ),
                onTap: () => mine.isEmpty
                    ? addStatus(context, ref)
                    : viewMine(context, ref, mine),
              ),
            ),
            const LiveSection(),
            if (official.isNotEmpty) ...[
              title(
                official.any((e) => e.kind == null) ? l10n.tabGroups : 'GudVib',
              ),
              card(
                Column(
                  children: [
                    for (final (i, entry) in official.indexed)
                      ListTile(
                        leading: officialPreview(entry, radius: 24),
                        title: Row(
                          spacing: 4,
                          children: [
                            Flexible(
                              child: Text(
                                entry.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (entry.kind != null) const OfficialBadge(),
                          ],
                        ),
                        subtitle: Text(ago(l10n, entry.posts.last.publishAt)),
                        onTap: () =>
                            viewOfficial(context, ref, official, start: i),
                      ),
                  ],
                ),
              ),
            ],
            if (recent.isNotEmpty) ...[
              title(l10n.recentStatuses),
              rows(recent),
            ],
            if (seen.isNotEmpty) ...[title(l10n.seenStatuses), rows(seen)],
            if (hidden.isNotEmpty) ...[
              title(l10n.mutedStatuses),
              rows(hidden, muted: true),
            ],
            if (others.isEmpty)
              Padding(
                padding: const EdgeInsets.all(Spacing.l),
                child: Text(
                  l10n.storiesEmptyBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
