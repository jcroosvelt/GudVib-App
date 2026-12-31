import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../contacts/requests.dart';
import '../../contacts/presentation/request_tile.dart';
import '../../account/account_repository.dart';
import '../../broadcast/broadcast_screens.dart';
import '../../broadcast/broadcasts.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/premium_badge.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/story_strip.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';
import '../../account/avatars.dart';
import '../../settings/preferences.dart';
import '../../lock/app_lock.dart';
import '../../lock/lock_screen.dart';
import '../../presence/presence.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../auth/data/auth_repository.dart';
import '../chats_controller.dart';
import 'encryption_repair.dart';
import '../data/chat_models.dart';
import '../../stories/presentation/status_actions.dart';
import 'conversation_parts.dart';
import 'chat_options.dart';
import '../../admin/announcement_banner.dart';
import '../../channels/channels_repository.dart';
import '../../channels/channels_screens.dart';
import '../../official/official.dart';

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final official = ref.watch(officialChannelsProvider);
    Widget row(Channel channel) => ChannelTile(
      channel,
      () => openFromSpaces(context, ref, ChannelScreen(channel.id)),
    );
    if (!ref.watch(demoModeProvider)) {
      return ConversationList(
        others: [
          for (final c in official) (c.lastAt, row(c)),
          // My broadcast lists, among the conversations.
          for (final list in ref.watch(broadcastsProvider))
            (list.at, BroadcastTile(list, key: ValueKey('b${list.id}'))),
        ],
      );
    }
    final chats = Demo.chats
        .where((c) => c.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        ListView(
          // Room for the floating button under the last chat.
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            const StoryStrip(),
            const AnnouncementBanner(),
            SearchField(
              hint: l10n.searchChats,
              onChanged: (value) => setState(() => _query = value),
            ),
            for (final channel in official)
              if (channel.name.toLowerCase().contains(_query.toLowerCase()))
                row(channel),
            for (final chat in chats) ChatTile(chat),
          ],
        ),
        Positioned(
          right: Spacing.m,
          bottom: Spacing.m,
          child: FloatingActionButton(
            tooltip: l10n.newMessage,
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            shape: const CircleBorder(),
            onPressed: () => context.push(Routes.contacts),
            child: const Icon(Icons.edit),
          ),
        ),
      ],
    );
  }
}

Future<void> _actions(
  BuildContext context,
  WidgetRef ref,
  Conversation chat,
) async {
  final l10n = AppLocalizations.of(context);
  Widget item(BuildContext sheet, IconData icon, String label, String value) =>
      ListTile(
        leading: Icon(icon),
        title: Text(label),
        onTap: () => Navigator.pop(sheet, value),
      );
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          item(
            sheet,
            Icons.push_pin_outlined,
            chat.pinned ? l10n.unpinChat : l10n.pinChat,
            'pin',
          ),
          item(
            sheet,
            chat.favorite ? Icons.star : Icons.star_outline,
            chat.favorite ? l10n.removeFavorite : l10n.addFavorite,
            'favorite',
          ),
          item(
            sheet,
            chat.locked ? Icons.lock_open : Icons.lock_outline,
            chat.locked ? l10n.unlockChat : l10n.lockChat,
            'lock',
          ),
          item(
            sheet,
            ref.read(preferencesProvider).mutedChats.contains(chat.id)
                ? Icons.notifications_active_outlined
                : Icons.notifications_off_outlined,
            ref.read(preferencesProvider).mutedChats.contains(chat.id)
                ? l10n.unmute
                : l10n.mute,
            'mute',
          ),
          item(
            sheet,
            chat.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
            chat.archived ? l10n.unarchive : l10n.archive,
            'archive',
          ),
          item(sheet, Icons.ios_share, l10n.exportChat, 'export'),
          item(sheet, Icons.delete_sweep_outlined, l10n.clearChat, 'clear'),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  await _apply(context, ref, chat, action);
}

/// Does what was chosen for [chat], by a long press or a slide.
Future<void> _apply(
  BuildContext context,
  WidgetRef ref,
  Conversation chat,
  String action,
) async {
  final l10n = AppLocalizations.of(context);
  final chats = ref.read(chatsProvider.notifier);
  // A locked conversation gives nothing away without the PIN.
  if (chat.locked &&
      !const ['pin', 'favorite', 'mute', 'archive'].contains(action)) {
    if (!await askPin(context, ref) || !context.mounted) return;
  }
  switch (action) {
    case 'mute':
      final prefs = ref.read(preferencesProvider);
      final muted = [...prefs.mutedChats];
      muted.remove(chat.id) || (muted..add(chat.id)).isNotEmpty;
      await ref
          .read(preferencesProvider.notifier)
          .change(prefs.copyWith(mutedChats: muted));
    case 'lock':
      if (!chat.locked && !ref.read(lockProvider).hasPin) {
        if (!await choosePin(context, ref)) return;
      }
      await chats.edit(chat.id, (c) => c.locked = !chat.locked);
    case 'pin':
      await chats.edit(chat.id, (c) => c.pinned = !chat.pinned);
    case 'archive':
      await chats.edit(chat.id, (c) => c.archived = !chat.archived);
    case 'favorite':
      await chats.edit(chat.id, (c) => c.favorite = !chat.favorite);
    case 'export':
      await exportChat(context, chat);
    case 'clear':
      if (await confirm(
        context,
        l10n.clearChat,
        l10n.clearChatQuestion,
        l10n.clearChat,
      )) {
        await chats.edit(chat.id, (c) {
          c.messages.clear();
          c.unread = 0;
        });
      }
  }
}

void _profile(BuildContext context, WidgetRef ref, Conversation chat) {
  final status = sortStories(ref.read(chatsProvider)).others
      .where((s) => s.key == chat.peerId)
      .firstOrNull;
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Avatar(
            chat.displayName,
            radius: 56,
            photo: false,
            group: chat.isGroup,
            image: chat.isGroup
                ? chat.photoBytes
                : ref.read(avatarProvider(chat.username)).value,
          ),
          const SizedBox(height: Spacing.m),
          Text(chat.displayName, style: Theme.of(context).textTheme.titleLarge),
          Text('@${chat.username}'),
        ],
      ),
      actions: [
        if (status != null)
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewStories(ref.context, ref, [status]);
            },
            child: Text(AppLocalizations.of(context).seeStatus),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.of(context).close),
        ),
      ],
    ),
  );
}

/// The conversations kept on this device.
class ConversationList extends ConsumerWidget {
  const ConversationList({
    this.groups = false,
    this.others = const [],
    this.header,
    this.button,
    this.archived = false,
    super.key,
  });

  /// The conversations put aside, instead of the others.
  final bool archived;

  /// The groups, for their tab, or the conversations between two people.
  final bool groups;

  /// Rows that are not conversations of this device, each with the time of its
  /// latest news: they take their place among the conversations.
  final List<(DateTime?, Widget)> others;

  /// Above the rows.
  final Widget? header;

  /// Instead of the button that starts a conversation.
  final Widget? button;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dates = MaterialLocalizations.of(context);
    final state = ref.watch(chatsProvider);
    final typing = state.typing;
    final conversations = [
      for (final chat in state.conversations)
        if (chat.isGroup == groups && chat.archived == archived) chat,
    ];
    final aside = archived
        ? 0
        : state.conversations
              .where((c) => c.isGroup == groups && c.archived)
              .length;
    final archive = aside == 0
        ? null
        : ListTile(
            leading: const SizedBox(
              width: 56,
              child: Icon(Icons.archive_outlined),
            ),
            title: Text(l10n.archivedChats(aside)),
            onTap: () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(l10n.archive)),
                  body: SafeArea(
                    child: ConversationList(groups: groups, archived: true),
                  ),
                ),
              ),
            ),
          );
    String preview(Conversation chat) {
      final last = chat.messages.lastOrNull;
      if (last == null) {
        return chat.isGroup
            ? l10n.memberCount(chat.members.length)
            : '@${chat.username}';
      }
      final text = last.deleted
          ? l10n.messageDeleted
          : voiceLine(l10n, last) ?? last.text;
      return chat.isGroup && !last.mine
          ? '${chat.authorOf(last)} : $text'
          : text;
    }

    // Those asking to connect come first, like a new message.
    final requests = groups || archived
        ? const <Contact>[]
        : ref.watch(requestsProvider).value ?? const <Contact>[];
    final ready = state.messaging != null;
    final (:swipe, :lines, :muted) = ref.watch(
      preferencesProvider.select(
        (p) => (swipe: p.swipeAction, lines: p.listLines, muted: p.mutedChats),
      ),
    );
    final offline = state.failure == AuthFailureReason.offline;
    final presence = ref.watch(presenceProvider);
    final stories = {for (final s in sortStories(state).others) s.key: s};
    String when(DateTime at) => DateUtils.isSameDay(at, DateTime.now())
        ? dates.formatTimeOfDay(TimeOfDay.fromDateTime(at))
        : dates.formatShortMonthDay(at);
    return Stack(
      children: [
        if (state.loading)
          const Center(child: CircularProgressIndicator())
        else if (conversations.isEmpty &&
            others.isEmpty &&
            archive == null &&
            requests.isEmpty)
          // Statuses stay above, even with nothing to list.
          Column(
            children: [
              if (offline) const OfflineBanner(),
              const StoryStrip(),
              ?header,
              Expanded(
                child: EmptyState(
                  icon: groups
                      ? Icons.group_outlined
                      : Icons.chat_bubble_outline,
                  title: groups ? l10n.groupsEmptyTitle : l10n.chatsEmptyTitle,
                  body: ready || state.failure != null
                      ? (groups ? l10n.groupsEmptyBody : l10n.chatsEmptyBody)
                      : encryptionProblemText(l10n, state.problem),
                ),
              ),
              if (state.problem != null) const EncryptionRepair(),
            ],
          )
        else
          ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              if (offline) const OfflineBanner(),
              if (!archived) const StoryStrip(),
              if (!groups && !archived) const AnnouncementBanner(),
              ?header,
              ?archive,
              for (final asking in requests)
                RequestTile(asking, key: ValueKey(asking.username)),
              ..._inOrder([
                for (final chat in conversations)
                  (
                    chat.pinned,
                    chat.messages.lastOrNull?.sentAt,
                    _Sliding(
                      key: ValueKey(chat.id),
                      action: swipe,
                      chat: chat,
                      muted: muted.contains(chat.id),
                      onSlide: (action) => _apply(context, ref, chat, action),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: Spacing.m,
                        ),
                        minVerticalPadding: 10,
                        horizontalTitleGap: 12,
                        // The photo alone shows who it is. Its own semantics node: a
                        // screen reader must still open the conversation on the row.
                        leading: Semantics(
                          container: true,
                          button: true,
                          label: groups
                              ? l10n.groupInfo
                              : presence[chat.username]?.online ?? false
                              ? '@${chat.username}, ${l10n.online}'
                              : '@${chat.username}',
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => groups
                                ? context.push(Routes.groupInfo(chat.id))
                                : _profile(context, ref, chat),
                            child: ExcludeSemantics(
                              child: Avatar(
                                chat.displayName,
                                ring:
                                    stories[groups ? chat.id : chat.peerId]
                                        ?.unseen ??
                                    false,
                                photo: false,
                                group: groups,
                                online:
                                    !groups &&
                                    (presence[chat.username]?.online ?? false),
                                image: groups
                                    ? chat.photoBytes
                                    : ref
                                          .watch(avatarProvider(chat.username))
                                          .value,
                              ),
                            ),
                          ),
                        ),
                        title: Row(
                          spacing: 4,
                          children: [
                            if (groups)
                              Icon(
                                Icons.group_outlined,
                                size: 15,
                                color: scheme.onSurfaceVariant,
                                semanticLabel: l10n.kindGroup,
                              ),
                            Flexible(
                              child: PremiumName(
                                chat.displayName,
                                username: chat.isGroup ? '' : chat.username,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Row(
                          spacing: 4,
                          children: [
                            // My own last message says so, and how far it went.
                            if (!chat.locked && !typing.contains(chat.id))
                              if (chat.messages.lastOrNull case final last?
                                  when last.mine &&
                                      !last.deleted &&
                                      last.call == null)
                                _Ticks(last),
                            Expanded(
                              child: Text(
                                chat.locked
                                    ? '🔒 ${l10n.lockedChat}'
                                    : typing.contains(chat.id)
                                    ? l10n.typingNow
                                    : preview(chat),
                                maxLines: lines - 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        onLongPress: () => _actions(context, ref, chat),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (chat.messages.isNotEmpty)
                              Text(
                                when(chat.messages.last.sentAt),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            const SizedBox(height: 6),
                            if (chat.pinned || chat.favorite)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (chat.favorite)
                                    const Icon(Icons.star, size: 14),
                                  if (chat.pinned)
                                    Icon(
                                      Icons.push_pin,
                                      size: 14,
                                      semanticLabel: l10n.pinned,
                                    ),
                                ],
                              ),
                            if (chat.unread > 0)
                              Badge(
                                largeSize: 20,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                ),
                                label: Text('${chat.unread}'),
                                backgroundColor: scheme.primary,
                                textColor: scheme.onPrimary,
                              )
                            else
                              const SizedBox(height: 18),
                          ],
                        ),
                        onTap: () async {
                          if (chat.locked && !await askPin(context, ref)) {
                            return;
                          }
                          if (context.mounted) {
                            await context.push(Routes.chat(chat.id));
                          }
                        },
                      ),
                    ),
                  ),
                for (final (at, row) in others) (false, at, row),
              ]),
            ],
          ),
        if (!archived && (button != null || ready))
          Positioned(
            right: Spacing.m,
            bottom: Spacing.m,
            child:
                button ??
                FloatingActionButton(
                  tooltip: groups ? l10n.createGroup : l10n.newMessage,
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  shape: const CircleBorder(),
                  onPressed: () =>
                      context.push(groups ? Routes.newGroup : Routes.contacts),
                  child: Icon(groups ? Icons.group_add : Icons.edit),
                ),
          ),
      ],
    );
  }
}

/// A conversation that can be slid to the left for the chosen action; it
/// stays in place.
class _Sliding extends StatelessWidget {
  const _Sliding({
    required this.action,
    required this.chat,
    required this.muted,
    required this.onSlide,
    required this.child,
    super.key,
  });

  final SwipeAction action;
  final Conversation chat;
  final bool muted;
  final Future<void> Function(String action) onSlide;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (action == SwipeAction.none) return child;
    final (icon, label, colour) = swipeLook(context, action, chat, muted);
    return Dismissible(
      key: ValueKey('swipe-${chat.id}'),
      direction: DismissDirection.endToStart,
      // The row comes back: it was asked for something, not thrown away.
      confirmDismiss: (_) async {
        await onSlide(action.name);
        return false;
      },
      background: ColoredBox(
        color: colour,
        child: Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 4,
              children: [
                Icon(icon, color: Colors.white),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      child: child,
    );
  }
}

/// The icon, name and colour of a slide, for [chat] when there is one.
(IconData, String, Color) swipeLook(
  BuildContext context,
  SwipeAction action, [
  Conversation? chat,
  bool muted = false,
]) {
  final l10n = AppLocalizations.of(context);
  return switch (action) {
    SwipeAction.archive => (
      chat?.archived ?? false
          ? Icons.unarchive_outlined
          : Icons.archive_outlined,
      chat?.archived ?? false ? l10n.unarchive : l10n.archive,
      const Color(0xFF5B6B8C),
    ),
    SwipeAction.pin => (
      Icons.push_pin_outlined,
      chat?.pinned ?? false ? l10n.swipeUnpin : l10n.swipePin,
      const Color(0xFF0B8A6F),
    ),
    SwipeAction.mute => (
      muted
          ? Icons.notifications_active_outlined
          : Icons.notifications_off_outlined,
      muted ? l10n.swipeUnmute : l10n.swipeMute,
      const Color(0xFFD9600A),
    ),
    SwipeAction.clear => (
      Icons.delete_sweep_outlined,
      l10n.swipeClear,
      const Color(0xFFC62828),
    ),
    SwipeAction.none => (Icons.block, l10n.swipeNone, const Color(0xFF8A8FA3)),
  };
}

/// Pinned rows first, then the latest news; without any, the order given.
List<Widget> _inOrder(List<(bool, DateTime?, Widget)> rows) {
  final places = {for (final (i, row) in rows.indexed) row: i};
  rows.sort((a, b) {
    if (a.$1 != b.$1) return a.$1 ? -1 : 1;
    final (x, y) = (a.$2, b.$2);
    if (x != null && y != null && x != y) return y.compareTo(x);
    if ((x == null) != (y == null)) return x == null ? 1 : -1;
    return places[a]!.compareTo(places[b]!);
  });
  return [for (final row in rows) row.$3];
}

class ChatTile extends StatelessWidget {
  const ChatTile(this.chat, {super.key});

  final DemoChat chat;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.m),
      minVerticalPadding: 10,
      horizontalTitleGap: 12,
      leading: Avatar(
        chat.name,
        group: chat.group,
        online: chat.online,
        // The mock-up shows the family group with the group icon.
        photo: chat.id != 'famille',
      ),
      title: PremiumName(
        chat.name,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
      subtitle: Text(
        chat.preview,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
      ),
      trailing: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              chat.time,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            if (chat.unread > 0)
              Badge(
                largeSize: 20,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                label: Text('${chat.unread}'),
                backgroundColor: scheme.primary,
                textColor: scheme.onPrimary,
              )
            else if (chat.read)
              Icon(Icons.done_all, size: 18, color: scheme.primary)
            else
              const SizedBox(height: 18),
          ],
        ),
      ),
      onTap: () => context.push(Routes.chat(chat.id)),
    );
  }
}

/// Before my last message in the list: one mark once sent, two once received,
/// two blue ones once read, a clock while it waits for the network.
class _Ticks extends StatelessWidget {
  const _Ticks(this.message);

  final ChatMessage message;

  static const readBlue = Color(0xFF1C9BEF);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (icon, label) = message.failed
        ? (Icons.error_outline, l10n.messageNotSent)
        : message.waiting
        ? (Icons.schedule, l10n.tickWaiting)
        : message.status >= ChatMessage.read
        ? (Icons.done_all, l10n.tickRead)
        : message.status >= ChatMessage.delivered
        ? (Icons.done_all, l10n.tickDelivered)
        : (Icons.done, l10n.tickSent);
    return Icon(
      icon,
      size: 17,
      semanticLabel: label,
      color: !message.waiting && message.status >= ChatMessage.read
          ? readBlue
          : Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}
