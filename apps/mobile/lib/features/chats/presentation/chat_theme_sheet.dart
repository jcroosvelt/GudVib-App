import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../settings/presentation/wallpaper_picker.dart';
import '../chats_controller.dart';
import 'chat_options.dart';

/// The look of one conversation: bubble colour, then background.
class ChatThemeSheet extends ConsumerWidget {
  const ChatThemeSheet(this.chatId, {super.key});

  final String chatId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final chosen = ref.watch(chatsProvider).byId(chatId)?.theme ?? 0;
    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(26, Spacing.s, 26, 0),
      child: Text(text, style: theme.textTheme.titleSmall),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: Spacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title(l10n.chatTheme),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Wrap(
                spacing: 4,
                children: [
                  for (var i = 0; i < chatThemes.length; i++)
                    IconButton(
                      tooltip: '${l10n.color} ${i + 1}',
                      onPressed: () => ref
                          .read(chatsProvider.notifier)
                          .edit(chatId, (chat) => chat.theme = i),
                      icon: CircleAvatar(
                        radius: 16,
                        backgroundColor:
                            chatThemes[i] ?? theme.colorScheme.primary,
                        child: i == chosen
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            title(l10n.wallpaperTitle),
            WallpaperPicker(chat: chatId),
          ],
        ),
      ),
    );
  }
}
