import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../browser/browser_screen.dart';
import '../../browser/link_text.dart';
import '../../media/presentation/media_views.dart';
import '../chats_controller.dart';
import '../data/chat_models.dart';
import '../data/messaging.dart';

/// The photos and videos, the documents and the links of a conversation, newest
/// first, as this device holds them.
class SharedMediaScreen extends ConsumerWidget {
  const SharedMediaScreen(this.chatId, {super.key});

  final String chatId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(chatsProvider);
    final messages = [
      for (final message
          in state.byId(chatId)?.messages.reversed ?? <ChatMessage>[])
        if (!message.deleted && !message.expired) message,
    ];
    final pictures = [
      for (final m in messages)
        if (m.media != null && !m.media!.file) m,
    ];
    final documents = [
      for (final m in messages)
        if (m.media?.file ?? false) m,
    ];
    final links = [
      for (final m in messages)
        for (final (_, _, uri) in findLinks(m.text)) (uri, m),
    ];
    final dates = MaterialLocalizations.of(context);
    Widget content(ChatMessage m) => MediaContent(
      m.media!,
      () => state.messaging!.mediaBytes(m.media!),
      held: m.mine ? null : () => state.messaging!.hasFile(m.media!),
    );
    Widget nothing(IconData icon) =>
        EmptyState(icon: icon, title: l10n.nothingShared, body: '');
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.sharedMedia),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.sharedPhotos),
              Tab(text: l10n.sharedDocuments),
              Tab(text: l10n.sharedLinks),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            pictures.isEmpty
                ? nothing(Icons.photo_library_outlined)
                : ListView(
                    padding: const EdgeInsets.all(Spacing.m),
                    children: [
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [for (final m in pictures) content(m)],
                      ),
                    ],
                  ),
            documents.isEmpty
                ? nothing(Icons.insert_drive_file_outlined)
                : ListView(
                    padding: const EdgeInsets.all(Spacing.m),
                    children: [
                      for (final m in documents)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Spacing.s),
                          child: content(m),
                        ),
                    ],
                  ),
            links.isEmpty
                ? nothing(Icons.link)
                : ListView(
                    children: [
                      for (final (uri, m) in links)
                        ListTile(
                          leading: const Icon(Icons.link),
                          title: Text(
                            '$uri',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(dates.formatShortDate(m.sentAt)),
                          onTap: () => openLink(context, uri),
                        ),
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}
