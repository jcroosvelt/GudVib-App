import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/coming_soon.dart';
import '../../../core/widgets/story_strip.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../../channels/channels_repository.dart';
import '../../channels/channels_screens.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/chat_models.dart';
import '../../../l10n/app_localizations.dart';
import '../../chats/presentation/chats_screen.dart';

class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    if (!ref.watch(demoModeProvider)) {
      return const _Groups();
    }
    final scheme = Theme.of(context).colorScheme;
    const bold = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);
    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      children: [
        const StoryStrip(),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, Spacing.m),
          child: Material(
            color: scheme.surfaceContainerLowest,
            elevation: 2,
            shadowColor: scheme.primary.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(Spacing.m),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
                child: const Icon(Icons.groups, size: 30),
              ),
              title: Text(l10n.createGroup, style: bold),
              subtitle: Text(l10n.createGroupHint),
              trailing: Icon(Icons.chevron_right, color: scheme.primary),
              onTap: () => comingSoon(context),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Spacing.m, 0, Spacing.m, 4),
          child: Text(l10n.yourGroups, style: bold.copyWith(fontSize: 15)),
        ),
        for (final group in Demo.groups)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 22,
              vertical: 6,
            ),
            leading: Avatar(group.name, group: true),
            title: Text(group.name, style: bold),
            subtitle: Text(
              l10n.memberCount(group.members),
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            trailing: group.pinned
                ? Icon(
                    Icons.push_pin,
                    color: scheme.primary,
                    semanticLabel: l10n.pinned,
                  )
                : group.unread > 0
                ? Badge(
                    largeSize: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    backgroundColor: const Color(0xFFD92D3A),
                    label: Text('${group.unread}'),
                  )
                : null,
            onTap: () => context.push(Routes.chat(group.id)),
          ),
      ],
    );
  }
}

/// Invitations waiting for an answer, then the groups of this device.
class _Groups extends ConsumerStatefulWidget {
  const _Groups();

  @override
  ConsumerState<_Groups> createState() => _GroupsState();
}

class _GroupsState extends ConsumerState<_Groups> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(chatsProvider.notifier).loadInvitations());
  }

  Future<void> _answer(Invitation invitation, bool accept) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(chatsProvider.notifier)
          .answerInvitation(invitation.id, accept: accept);
    } on AuthFailure catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(l10n, error.reason))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The messaging may only be ready after this screen.
    ref.listen(
      chatsProvider.select((s) => s.messaging),
      (_, messaging) => ref.read(chatsProvider.notifier).loadInvitations(),
    );
    return Column(
      children: [
        for (final invitation in ref.watch(invitationsProvider))
          Card(
            margin: const EdgeInsets.fromLTRB(
              Spacing.m,
              Spacing.s,
              Spacing.m,
              0,
            ),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.s),
              child: Column(
                children: [
                  ListTile(
                    leading: Avatar(invitation.from, group: true),
                    title: Text(l10n.groupInvitationFrom(invitation.from)),
                    subtitle: Text('@${invitation.handle}'),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => _answer(invitation, false),
                        child: Text(l10n.declineInvitation),
                      ),
                      const SizedBox(width: Spacing.s),
                      FilledButton(
                        onPressed: () => _answer(invitation, true),
                        child: Text(l10n.acceptInvitation),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const Expanded(child: _Spaces()),
      ],
    );
  }
}

/// Private groups, public groups and channels, in one list.
class _Spaces extends ConsumerWidget {
  const _Spaces();

  Future<void> _new(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final group = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.group_add),
              title: Text(l10n.createGroup),
              onTap: () => Navigator.pop(sheet, true),
            ),
            ListTile(
              leading: const Icon(Icons.campaign),
              title: Text(l10n.createChannel),
              onTap: () => Navigator.pop(sheet, false),
            ),
          ],
        ),
      ),
    );
    if (group == null || !context.mounted) return;
    // A group chooses private or public on its own screen.
    if (group) {
      await context.push(Routes.newGroup);
      ref.invalidate(myChannelsProvider);
    } else {
      await openFromSpaces(context, ref, const NewChannelScreen());
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final channels = ref.watch(myChannelsProvider);
    return ConversationList(
      groups: true,
      header: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.m),
            horizontalTitleGap: 12,
            leading: CircleAvatar(
              radius: 28,
              backgroundColor: scheme.surfaceContainerHigh,
              child: Icon(Icons.travel_explore, color: scheme.primary),
            ),
            title: Text(
              l10n.discover,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            onTap: () => openFromSpaces(context, ref, const DiscoverScreen()),
          ),
          // The private groups stay readable without the server.
          if (channels.hasError)
            TextButton.icon(
              onPressed: () => ref.invalidate(myChannelsProvider),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.channelsFailed),
            ),
        ],
      ),
      others: [
        for (final channel in channels.value ?? const <Channel>[])
          // The official accounts are among the conversations.
          if (channel.official == null)
            (
              channel.lastAt,
              ChannelTile(
                channel,
                () => openFromSpaces(context, ref, ChannelScreen(channel.id)),
              ),
            ),
      ],
      button: FloatingActionButton(
        tooltip: l10n.newSpace,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: const CircleBorder(),
        onPressed: () => _new(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }
}
