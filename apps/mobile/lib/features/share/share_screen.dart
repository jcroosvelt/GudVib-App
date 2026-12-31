import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/device/share_bridge.dart';
import '../../core/widgets/brand_scaffold.dart';
import '../../l10n/app_localizations.dart';
import '../chats/data/messaging.dart' show newId;
import '../chats/chats_controller.dart';
import '../chats/data/chat_models.dart';
import '../chats/presentation/chat_avatar.dart';
import '../lock/lock_screen.dart';
import '../media/data/media_models.dart';
import '../media/data/media_prepare.dart';
import 'share_files_web.dart' if (dart.library.io) 'share_files_io.dart';

/// How many conversations may receive the same share at once.
const _most = 5;

/// What another application shared: choose who receives it, then send. Nothing
/// leaves before the button.
class ShareScreen extends ConsumerStatefulWidget {
  const ShareScreen(this.shared, {super.key});

  final SharedIn shared;

  @override
  ConsumerState<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends ConsumerState<ShareScreen> {
  late final _text = TextEditingController(text: widget.shared.text);
  late final _chosen = <String>{};
  var _sending = false;

  @override
  void initState() {
    super.initState();
    final asked = widget.shared.chat;
    final chat = ref
        .read(chatsProvider)
        .conversations
        .where((c) => c.id == asked && !c.locked)
        .firstOrNull;
    if (chat != null) _chosen.add(chat.id);
  }

  @override
  void dispose() {
    _text.dispose();
    // The copies are of no more use.
    for (final file in widget.shared.files) {
      unawaited(forgetShared(file.path));
    }
    super.dispose();
  }

  /// Photos and videos are prepared as from the gallery; the rest goes as it
  /// is. Null when one cannot be sent.
  Future<MediaDraft?> _draft(SharedFile file) async {
    final source = XFile(file.path, name: file.name, mimeType: file.mime);
    try {
      // A GIF stays one, and is not turned into a still photo.
      if (file.mime.startsWith('image/') && file.mime != 'image/gif') {
        return await preparePhoto(source);
      }
      if (file.mime.startsWith('video/')) return await prepareVideo(source);
      final length = await source.length();
      if (length == 0 || length > maxMediaBytes) return null;
      return MediaDraft.file(await source.readAsBytes(), file.name);
    } on Exception {
      return null;
    }
  }

  Future<void> _send() async {
    if (_sending || _chosen.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.maybeOf(context);
    final navigator = Navigator.of(context);
    final chats = ref.read(chatsProvider.notifier);
    final to = _chosen.toList();
    var text = _text.text.trim();
    setState(() => _sending = true);
    var failed = 0;
    final drafts = <MediaDraft>[];
    for (final file in widget.shared.files) {
      final draft = await _draft(file);
      if (draft == null) {
        failed++;
      } else {
        drafts.add(draft);
      }
    }
    // Pictures shared together stay together.
    if (drafts.length > 1) {
      final album = newId();
      for (final (index, draft) in drafts.indexed) {
        if (draft.name == null) drafts[index] = draft.inAlbum(album);
      }
    }
    var sent = false;
    for (final chat in to) {
      try {
        if (drafts.isEmpty) {
          if (text.isEmpty) continue;
          await chats.send(chat, text);
        } else {
          for (final (index, draft) in drafts.indexed) {
            await chats.sendMedia(chat, draft, caption: index == 0 ? text : '');
          }
        }
        sent = true;
      } on Exception {
        failed++;
      }
    }
    if (failed > 0) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.shareSomeFailed)));
    }
    if (!mounted) return;
    if (!sent) {
      setState(() => _sending = false);
      return;
    }
    navigator.pop();
    if (to.length == 1) unawaited(router?.push('/chat/${to.first}'));
  }

  Future<void> _toggle(Conversation chat) async {
    if (_chosen.contains(chat.id)) {
      setState(() => _chosen.remove(chat.id));
      return;
    }
    if (_chosen.length >= _most) return;
    // A locked conversation asks for its code here too.
    if (chat.locked && !await askPin(context, ref)) return;
    if (mounted) setState(() => _chosen.add(chat.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(chatsProvider);
    final mine = state.messaging?.userId ?? '';
    final chats = [
      for (final chat in state.conversations)
        if (!chat.left && chat.maySend(mine)) chat,
    ];
    final files = widget.shared.files;
    return BrandScaffold(
      leading: const CloseButton(),
      title: Text(l10n.shareTo),
      floatingActionButton: _chosen.isEmpty
          ? null
          : FloatingActionButton(
              tooltip: l10n.send,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              shape: const CircleBorder(),
              onPressed: _sending ? null : _send,
              child: _sending
                  ? SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.send),
            ),
      body: ListView(
        padding: const EdgeInsets.only(top: Spacing.s, bottom: 96),
        children: [
          if (files.isNotEmpty)
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
                itemCount: files.length,
                separatorBuilder: (_, _) => const SizedBox(width: Spacing.s),
                itemBuilder: (_, i) => _Shared(files[i]),
              ),
            ),
          if (widget.shared.missed > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
              child: Text(
                l10n.shareMissed,
                style: TextStyle(color: scheme.error),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(Spacing.m),
            child: TextField(
              textCapitalization: TextCapitalization.sentences,
              controller: _text,
              maxLength: 4000,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: l10n.shareMessage,
                counterText: '',
              ),
            ),
          ),
          if (chats.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Spacing.l),
              child: Text(l10n.nothingFound, textAlign: TextAlign.center),
            ),
          for (final chat in chats)
            ListTile(
              leading: ChatAvatar(chat, radius: 22),
              title: Text(
                chat.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: Icon(
                _chosen.contains(chat.id)
                    ? Icons.check_circle
                    : chat.locked
                    ? Icons.lock_outline
                    : Icons.circle_outlined,
                color: _chosen.contains(chat.id)
                    ? scheme.primary
                    : scheme.outline,
              ),
              selected: _chosen.contains(chat.id),
              onTap: _sending ? null : () => _toggle(chat),
            ),
        ],
      ),
    );
  }
}

/// One of the files to be sent.
class _Shared extends StatelessWidget {
  const _Shared(this.file);

  final SharedFile file;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget named(IconData icon) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: scheme.primary),
        const SizedBox(height: 4),
        Text(
          file.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11),
        ),
      ],
    );
    return Semantics(
      label: file.name,
      child: Container(
        width: 92,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
        ),
        child: file.mime.startsWith('image/')
            ? sharedImage(file.path, named(Icons.image_outlined))
            : Padding(
                padding: const EdgeInsets.all(6),
                child: named(
                  file.mime.startsWith('video/')
                      ? Icons.videocam_outlined
                      : Icons.insert_drive_file_outlined,
                ),
              ),
      ),
    );
  }
}
