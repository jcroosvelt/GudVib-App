import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/network/net_client_web.dart'
    if (dart.library.io) '../../../core/network/net_client_io.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/brand_scaffold.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../chats/chats_controller.dart';
import '../../chats/data/chat_models.dart';
import '../../chats/presentation/chat_options.dart';
import 'network_screens.dart';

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
    final choice = await showModalBottomSheet<String>(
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
              onTap: () => Navigator.pop(sheet, 'voices'),
            ),
            ListTile(
              leading: const Icon(Icons.hide_image_outlined),
              title: Text(l10n.removeMedia),
              subtitle: Text(l10n.removeMediaHint),
              onTap: () => Navigator.pop(sheet, 'media'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(l10n.clearChat),
              onTap: () => Navigator.pop(sheet, 'clear'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    final chats = ref.read(chatsProvider.notifier);
    if (choice == 'voices') {
      await chats.removeVoices(chat.id);
    } else if (choice == 'media') {
      await chats.removeMedia(chat.id);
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
      body: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.cloud_upload_outlined),
            title: Text(l10n.chatBackup),
            subtitle: Text(l10n.transferChatsHint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.backup),
          ),
          ListTile(
            leading: const Icon(Icons.data_usage),
            title: Text(l10n.networkUsage),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _show(context, const NetworkUsageScreen()),
          ),
          if (canUseProxy)
            ListTile(
              leading: const Icon(Icons.vpn_lock_outlined),
              title: Text(l10n.proxy),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _show(context, const ProxyScreen()),
            ),
          const Divider(),
          Expanded(child: _sizes(context, ref, l10n, scheme, state)),
        ],
      ),
    );
  }

  static void _show(BuildContext context, Widget screen) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  Widget _sizes(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ColorScheme scheme,
    ChatsState state,
  ) {
    return FutureBuilder(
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
            (sizes[c.id]?.messages ?? 0) +
            (sizes[c.id]?.voices ?? 0) +
            (sizes[c.id]?.media ?? 0);
        final chats = [...state.conversations]
          ..sort((a, b) => of(b).compareTo(of(a)));
        final messages = sizes.values.fold(0, (a, s) => a + s.messages);
        final voices = sizes.values.fold(0, (a, s) => a + s.voices);
        final files = sizes.values.fold(0, (a, s) => a + s.media);
        final total = messages + voices + files;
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
                    child: SizedBox(
                      height: 10,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (bytes, color) in [
                            (voices, const Color(0xFFFF9A2E)),
                            (files, const Color(0xFFD81B60)),
                            (messages, scheme.primary),
                          ])
                            if (bytes > 0)
                              Expanded(
                                flex: 1 + bytes * 1000 ~/ total,
                                child: ColoredBox(color: color),
                              ),
                        ],
                      ),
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
                        const Color(0xFFD81B60),
                        '${l10n.mediaFiles} : ${_size(files)}',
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
    );
  }
}
