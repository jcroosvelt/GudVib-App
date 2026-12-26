import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/empty_state.dart';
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
    return ListView(
      padding: const EdgeInsets.only(bottom: Spacing.m),
      children: [
        const DemoBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.m,
            Spacing.m,
            Spacing.m,
            0,
          ),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: l10n.searchChats,
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              filled: true,
              border: OutlineInputBorder(
                borderSide: BorderSide.none,
                borderRadius: BorderRadius.circular(Spacing.l),
              ),
            ),
          ),
        ),
        const StoryStrip(),
        for (final chat in chats) ChatTile(chat),
      ],
    );
  }
}

class ChatTile extends StatelessWidget {
  const ChatTile(this.chat, {super.key});

  final DemoChat chat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Avatar(chat.name, group: chat.group, online: chat.online),
      title: Text(
        chat.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        chat.preview,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(chat.time, style: theme.textTheme.labelSmall),
          if (chat.unread > 0) ...[
            const SizedBox(height: 4),
            Badge(
              label: Text('${chat.unread}'),
              backgroundColor: theme.colorScheme.primary,
              textColor: theme.colorScheme.onPrimary,
            ),
          ],
        ],
      ),
      onTap: () => context.push(Routes.chat(chat.id)),
    );
  }
}
