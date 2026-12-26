import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../chats/chats_controller.dart';
import '../../chats/presentation/chat_options.dart';

/// Space taken on this device by each conversation.
class StorageScreen extends ConsumerWidget {
  const StorageScreen({super.key});

  static String _size(int bytes) => bytes < 1024
      ? '$bytes o'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} Ko'
      : '${(bytes / 1024 / 1024).toStringAsFixed(1)} Mo';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(chatsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.menuStorage)),
      body: FutureBuilder<Map<String, int>>(
        future: state.messaging?.sizes(),
        builder: (context, snapshot) {
          final sizes = snapshot.data ?? const <String, int>{};
          if (state.conversations.isEmpty) {
            return EmptyState(
              icon: Icons.sd_storage_outlined,
              title: l10n.chatsEmptyTitle,
              body: l10n.storageHint,
            );
          }
          final total = sizes.values.fold(0, (a, b) => a + b);
          final chats = [...state.conversations]
            ..sort((a, b) => (sizes[b.id] ?? 0).compareTo(sizes[a.id] ?? 0));
          return ListView(
            children: [
              ListTile(
                title: Text(
                  _size(total),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                subtitle: Text(l10n.storageHint),
              ),
              const Divider(),
              for (final chat in chats)
                ListTile(
                  leading: Avatar(chat.displayName, photo: false),
                  title: Text(chat.displayName),
                  subtitle: Text(_size(sizes[chat.id] ?? 0)),
                  trailing: IconButton(
                    tooltip: l10n.clearChat,
                    icon: const Icon(Icons.delete_sweep_outlined),
                    onPressed: chat.messages.isEmpty
                        ? null
                        : () async {
                            if (await confirm(
                              context,
                              l10n.clearChat,
                              l10n.clearChatQuestion,
                              l10n.clearChat,
                            )) {
                              await ref.read(chatsProvider.notifier).edit(
                                chat.id,
                                (c) {
                                  c.messages.clear();
                                  c.unread = 0;
                                },
                              );
                            }
                          },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
