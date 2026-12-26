import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/chat_models.dart';
import '../../chats/presentation/chat_options.dart';

/// Space taken on this device by each conversation, and how to free it.
class StorageScreen extends ConsumerWidget {
  const StorageScreen({super.key});

  static String _size(int bytes) => bytes < 1024
      ? '$bytes o'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} Ko'
      : '${(bytes / 1024 / 1024).toStringAsFixed(1)} Mo';

  Future<void> _free(
    BuildContext context,
    WidgetRef ref,
    Conversation chat,
  ) async {
    final l10n = AppLocalizations.of(context);
    final voices = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.mic_off_outlined),
              title: Text(l10n.removeVoices),
              subtitle: Text(l10n.removeVoicesHint),
              onTap: () => Navigator.pop(sheet, true),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(l10n.clearChat),
              onTap: () => Navigator.pop(sheet, false),
            ),
          ],
        ),
      ),
    );
    if (voices == null || !context.mounted) return;
    final chats = ref.read(chatsProvider.notifier);
    if (voices) {
      await chats.removeVoices(chat.id);
    } else if (await confirm(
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(chatsProvider);
    return BrandScaffold(
      leading: const BackButton(),
      title: Text(l10n.menuStorage),
      body: FutureBuilder(
        future: state.messaging?.sizes(),
        builder: (context, snapshot) {
          if (state.conversations.isEmpty) {
            return EmptyState(
              icon: Icons.sd_storage_outlined,
              title: l10n.chatsEmptyTitle,
              body: l10n.storageHint,
            );
          }
          final sizes = snapshot.data ?? const {};
          int of(Conversation c) =>
              (sizes[c.id]?.messages ?? 0) + (sizes[c.id]?.voices ?? 0);
          final chats = [...state.conversations]
            ..sort((a, b) => of(b).compareTo(of(a)));
          final messages = sizes.values.fold(0, (a, s) => a + s.messages);
          final voices = sizes.values.fold(0, (a, s) => a + s.voices);
          final total = messages + voices;
          Widget legend(Color color, String text) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(radius: 5, backgroundColor: color),
              const SizedBox(width: 6),
              Text(text),
            ],
          );
          return ListView(
            padding: const EdgeInsets.only(bottom: Spacing.l),
            children: [
              Padding(
                padding: const EdgeInsets.all(Spacing.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _size(total),
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(l10n.storageHint),
                    const SizedBox(height: Spacing.m),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        minHeight: 10,
                        value: total == 0 ? 0 : voices / total,
                        color: const Color(0xFFFF9A2E),
                        backgroundColor: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: Spacing.s),
                    Wrap(
                      spacing: Spacing.m,
                      children: [
                        legend(
                          const Color(0xFFFF9A2E),
                          '${l10n.voiceNotes} : ${_size(voices)}',
                        ),
                        legend(
                          scheme.primary,
                          '${l10n.textMessages} : ${_size(messages)}',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(),
              for (final chat in chats)
                ListTile(
                  leading: Avatar(
                    chat.displayName,
                    photo: false,
                    group: chat.isGroup,
                    image: chat.photoBytes,
                  ),
                  title: Text(
                    chat.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(_size(of(chat))),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: chat.messages.isEmpty
                      ? null
                      : () => _free(context, ref, chat),
                ),
            ],
          );
        },
      ),
    );
  }
}
