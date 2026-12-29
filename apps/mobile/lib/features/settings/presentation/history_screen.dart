import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../chats/chats_controller.dart';
import '../../chats/presentation/chat_options.dart';
import 'settings_widgets.dart';

/// What is kept of the conversations on this device: keep a copy, or empty it.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final chats = ref.watch(chatsProvider).conversations;
    return SectionPage(
      title: l10n.chatHistory,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
          child: Text(l10n.chatHistoryHint),
        ),
        for (final chat in chats)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 26),
            title: Text(chat.displayName),
            trailing: IconButton(
              tooltip: l10n.exportChat,
              icon: const Icon(Icons.ios_share),
              onPressed: () => exportChat(context, chat),
            ),
          ),
        if (chats.isNotEmpty)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 26),
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(l10n.clearAllChats),
            onTap: () async {
              final controller = ref.read(chatsProvider.notifier);
              if (await confirm(
                context,
                l10n.clearAllChats,
                l10n.clearAllChatsQuestion,
                l10n.clearAllChats,
              )) {
                for (final chat in chats) {
                  await controller.edit(chat.id, (c) {
                    c.messages.clear();
                    c.unread = 0;
                  });
                }
              }
            },
          ),
      ],
    );
  }
}
