import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../chats/data/chat_models.dart';
import '../chats/presentation/voice_player.dart';
import '../media/data/media_models.dart';
import '../media/presentation/media_views.dart';

final _voice = RegExp(r'^vocal-(\d{1,7})\.(m4a|webm)$');

/// The file of a publication: a voice note plays, anything else is shown as in
/// a conversation.
class PostFile extends StatefulWidget {
  const PostFile(this.media, this.load, {this.keep, this.held, super.key});

  final MediaRef media;
  final MediaLoader load;

  /// Brings the file to this device as soon as the publication is shown.
  final Future<void> Function()? keep;

  /// Whether the file is on this device.
  final Future<bool> Function()? held;

  @override
  State<PostFile> createState() => _PostFileState();
}

class _PostFileState extends State<PostFile> {
  @override
  void initState() {
    super.initState();
    widget.keep?.call();
  }

  @override
  Widget build(BuildContext context) {
    final PostFile(:media, :load) = widget;
    final l10n = AppLocalizations.of(context);
    final seconds = media.mime.startsWith('audio/')
        ? _voice.firstMatch(media.name ?? '')?.group(1)
        : null;
    if (seconds == null) {
      return MediaContent(media, load, held: widget.held);
    }
    final length = int.parse(seconds);
    return VoicePlayer(
      load: () async {
        final bytes = await load();
        return bytes == null ? null : Voice(bytes, media.mime, length);
      },
      label: Voice(const [], media.mime, length).label,
      color: Theme.of(context).colorScheme.onSurface,
      playLabel: l10n.play,
      pauseLabel: l10n.pause,
      goneLabel: l10n.mediaGone,
    );
  }
}
