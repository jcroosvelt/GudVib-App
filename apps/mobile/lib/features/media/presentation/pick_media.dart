// Choosing a photo or a video, and looking at it before it leaves.
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../data/media_models.dart';
import '../data/media_prepare.dart';
import 'media_views.dart';

enum _Source { photo, video, camera, camcorder }

typedef ComposedMedia = ({MediaDraft draft, String caption, bool download});

/// The menu, the gallery or the camera of the system, then the preview. Null
/// when given up or refused; the reason is then said.
Future<ComposedMedia?> composeMedia(
  BuildContext context, {
  bool status = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final source = await showModalBottomSheet<_Source>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheet) {
      Widget tile(
        _Source value,
        IconData icon,
        String label,
        List<Color> colors,
      ) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Material(
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
              ),
              child: InkWell(
                onTap: () => Navigator.pop(sheet, value),
                child: SizedBox(
                  height: 84,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: Colors.white, size: 28),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 0, 11, Spacing.m),
          child: Row(
            children: [
              tile(_Source.photo, Icons.photo_library, l10n.mediaPhoto, const [
                Color(0xFF0B45E6),
                Color(0xFF29B6F6),
              ]),
              tile(_Source.video, Icons.video_library, l10n.mediaVideo, const [
                Color(0xFF6A1B9A),
                Color(0xFFD81B60),
              ]),
              // A browser opens the same file window for these.
              if (!kIsWeb) ...[
                tile(
                  _Source.camera,
                  Icons.photo_camera,
                  l10n.mediaCamera,
                  const [Color(0xFFFB8C00), Color(0xFFE53935)],
                ),
                tile(
                  _Source.camcorder,
                  Icons.videocam,
                  l10n.mediaCamcorder,
                  const [Color(0xFF00897B), Color(0xFF2E7D32)],
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
  if (source == null) return null;
  final picker = ImagePicker();
  final MediaDraft draft;
  try {
    final video = source == _Source.video || source == _Source.camcorder;
    final from = source == _Source.photo || source == _Source.video
        ? ImageSource.gallery
        : ImageSource.camera;
    final file = video
        ? await picker.pickVideo(source: from)
        // The system reduces first: less to redo here, and HEIC becomes JPEG.
        : await picker.pickImage(
            source: from,
            maxWidth: photoSide.toDouble(),
            maxHeight: photoSide.toDouble(),
            imageQuality: 92,
          );
    if (file == null) return null;
    draft = video ? await prepareVideo(file) : await preparePhoto(file);
  } on MediaError catch (error) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (error.problem) {
          MediaProblem.tooLarge => l10n.mediaTooLarge,
          MediaProblem.unsupported => l10n.mediaUnsupported,
        }),
      ),
    );
    return null;
  } on Exception {
    // Camera or gallery refused.
    messenger.showSnackBar(SnackBar(content: Text(l10n.mediaUnsupported)));
    return null;
  }
  if (status && (draft.seconds ?? 0) > maxStatusVideoSeconds) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.videoTooLong)));
    return null;
  }
  return navigator.push(
    MaterialPageRoute<ComposedMedia>(
      builder: (_) => _Preview(draft, status: status),
    ),
  );
}

class _Preview extends StatefulWidget {
  const _Preview(this.draft, {required this.status});

  final MediaDraft draft;
  final bool status;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  final _caption = TextEditingController();
  var _download = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  void _send() => Navigator.pop<ComposedMedia>(context, (
    draft: widget.draft,
    caption: _caption.text.trim(),
    download: _download,
  ));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final brand = Theme.of(context).colorScheme;
    return Theme(
      data: ThemeData.dark(),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: draft.video
                    ? VideoView(draft.bytes, draft.mime)
                    : Center(child: Image.memory(draft.bytes)),
              ),
              if (widget.status)
                SwitchListTile(
                  title: Text(l10n.allowDownload),
                  activeThumbColor: brand.onPrimary,
                  activeTrackColor: brand.primary,
                  value: _download,
                  onChanged: (value) => setState(() => _download = value),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _caption,
                        maxLength: 200,
                        minLines: 1,
                        maxLines: 3,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: l10n.addCaption,
                          counterText: '',
                          filled: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: Spacing.s),
                    IconButton.filled(
                      tooltip: widget.status ? l10n.publish : l10n.send,
                      style: IconButton.styleFrom(
                        fixedSize: const Size(52, 52),
                        backgroundColor: brand.primary,
                        foregroundColor: brand.onPrimary,
                      ),
                      icon: const Icon(Icons.send),
                      onPressed: _send,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
