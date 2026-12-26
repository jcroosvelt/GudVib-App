import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/story_strip.dart';
import '../../../demo/demo_data.dart';
import '../../../demo/demo_mode.dart';
import '../../../l10n/app_localizations.dart';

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
    if (!ref.watch(demoModeProvider)) {
      return EmptyState(
        icon: Icons.chat_bubble_outline,
        title: l10n.chatsEmptyTitle,
        body: l10n.chatsEmptyBody,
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
            SearchField(
              hint: l10n.searchChats,
              onChanged: (value) => setState(() => _query = value),
            ),
            const StoryStrip(),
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
      title: Text(
        chat.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
      subtitle: Text(
        chat.preview,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
      ),
      trailing: Column(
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
      onTap: () => context.push(Routes.chat(chat.id)),
    );
  }
}
