// Choosing a photo or a video, and looking at it before it leaves.
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../data/gallery.dart';
import '../data/media_models.dart';
import '../data/media_prepare.dart';
import 'gallery_screen.dart';
import 'media_views.dart';

enum _Source { gallery, photo, video, camera, camcorder, file }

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
  final gallery = ProviderScope.containerOf(context).read(galleryProvider);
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
              if (gallery != null)
                tile(_Source.gallery, Icons.photo_library, l10n.gallery, const [
                  Color(0xFF0B45E6),
                  Color(0xFF29B6F6),
                ])
              else ...[
                tile(
                  _Source.photo,
                  Icons.photo_library,
                  l10n.mediaPhoto,
                  const [Color(0xFF0B45E6), Color(0xFF29B6F6)],
                ),
                tile(
                  _Source.video,
                  Icons.video_library,
                  l10n.mediaVideo,
                  const [Color(0xFF6A1B9A), Color(0xFFD81B60)],
                ),
              ],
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
              // A status shows pictures, not documents.
              if (!status)
                tile(
                  _Source.file,
                  Icons.insert_drive_file,
                  l10n.mediaDocument,
                  const [Color(0xFF455A64), Color(0xFF1E88E5)],
                ),
            ],
          ),
        ),
      );
    },
  );
  if (source == null) return null;
  if (source == _Source.file) return _composeFile(navigator, messenger, l10n);
  final picker = ImagePicker();
  final MediaDraft draft;
  try {
    var video = source == _Source.video || source == _Source.camcorder;
    XFile? file;
    if (source == _Source.gallery) {
      final item = await navigator.push(
        MaterialPageRoute<GalleryItem>(builder: (_) => GalleryScreen(gallery!)),
      );
      if (item == null) return null;
      video = item.seconds != null;
      file = await item.file();
    } else {
      final from = source == _Source.photo || source == _Source.video
          ? ImageSource.gallery
          : ImageSource.camera;
      file = video
          ? await picker.pickVideo(source: from)
          // The system reduces first: less to redo, and HEIC becomes JPEG.
          : await picker.pickImage(
              source: from,
              maxWidth: photoSide.toDouble(),
              maxHeight: photoSide.toDouble(),
              imageQuality: 92,
            );
    }
    if (file == null) return null;
    draft = video
        ? await _whilePreparing(
            navigator,
            l10n,
            (progress) => prepareVideo(file!, onProgress: progress),
          )
        : await preparePhoto(file);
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

/// A compression takes a while: says so, over a screen that cannot be left.
Future<T> _whilePreparing<T>(
  NavigatorState navigator,
  AppLocalizations l10n,
  Future<T> Function(void Function(double)) work,
) async {
  final progress = ValueNotifier<double?>(null);
  final route = DialogRoute<void>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(l10n.preparingVideo),
        content: ValueListenableBuilder(
          valueListenable: progress,
          builder: (context, value, _) => LinearProgressIndicator(value: value),
        ),
      ),
    ),
  );
  navigator.push(route);
  var done = false;
  try {
    return await work((value) {
      if (!done) progress.value = value.clamp(0, 1).toDouble();
    });
  } finally {
    done = true;
    navigator.removeRoute(route);
  }
}

/// Any file, sent without a change: a photo or a video keeps its quality.
Future<ComposedMedia?> _composeFile(
  NavigatorState navigator,
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
) async {
  final MediaDraft draft;
  try {
    final picked = await FilePicker.pickFile();
    if (picked == null) return null;
    final length = await picked.length();
    if (length == null || length > maxMediaBytes || length == 0) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.mediaTooLarge)));
      return null;
    }
    draft = MediaDraft.file(await picked.readAsBytes(), picked.name);
  } on Exception {
    messenger.showSnackBar(SnackBar(content: Text(l10n.mediaUnsupported)));
    return null;
  }
  if (!navigator.mounted) return null;
  final send = await showDialog<bool>(
    context: navigator.context,
    builder: (context) => AlertDialog(
      title: Text(l10n.sendFile),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Text(
            '${draft.name}\n${fileSize(draft.bytes.length)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          // The original of a picture still says where it was taken.
          if (draft.mime.startsWith('image/') ||
              draft.mime.startsWith('video/'))
            Text(l10n.originalWarning),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.close),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.send),
        ),
      ],
    ),
  );
  return send == true ? (draft: draft, caption: '', download: false) : null;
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
