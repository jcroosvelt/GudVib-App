import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../chats_controller.dart';

/// Favourite conversations and messages, all kept on this device.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final chats = ref.watch(chatsProvider).conversations;
    final rows = [
      for (final chat in chats)
        if (chat.favorite && !chat.locked)
          ListTile(
            leading: Avatar(
              chat.displayName,
              photo: false,
              group: chat.isGroup,
              image: chat.photoBytes,
            ),
            title: Text(chat.displayName),
            subtitle: Text(
              chat.isGroup ? chat.displayName : '@${chat.username}',
            ),
            trailing: const Icon(Icons.star),
            onTap: () => context.push(Routes.chat(chat.id)),
          ),
      for (final chat in chats.where((c) => !c.locked))
        for (final message in chat.messages.reversed)
          if (message.starred)
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: Text(
                message.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(chat.displayName),
              onTap: () => context.push(Routes.chat(chat.id)),
            ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.favorites)),
      body: rows.isEmpty
          ? EmptyState(
              icon: Icons.star_outline,
              title: l10n.noFavorites,
              body: l10n.noFavoritesBody,
            )
          : ListView(children: rows),
    );
  }
}
