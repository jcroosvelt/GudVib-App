// Choosing a photo or a video, and looking at it before it leaves.
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../scheduled/schedule_ui.dart';
import '../../scheduled/scheduled.dart';
import '../../auth/auth_controller.dart';
import '../../chats/data/messaging.dart' show newId;
import '../data/crop.dart';
import '../data/gallery.dart';
import '../data/media_models.dart';
import '../data/media_prepare.dart';
import '../data/photo_effects.dart';
import 'crop_screen.dart';
import 'gallery_screen.dart';
import 'media_views.dart';

enum _Source {
  gallery,
  photo,
  video,
  camera,
  camcorder,
  file,
  position,
  card,
  capsule,
}

/// [schedule] is set by a long press on send: it leaves at that hour.
typedef ComposedMedia = ({
  MediaDraft draft,
  String caption,
  bool download,
  Schedule? schedule,
});

/// Where the photo being taken is meant to go: Android may close the
/// application while the camera is open.
const pendingCaptureKey = 'gudvib.capture';

/// The largest side asked of the camera: the phone reduces it itself, quickly
/// and without filling its memory.
const _cameraSide = 4096.0;

/// The menu, the gallery or the camera of the system, then the preview. Null
/// when given up or refused; the reason is then said.
///
/// With [onEach] the gallery lets several be chosen: each one is handed to it
/// as soon as it is ready, in the order chosen, and null is returned.
Future<ComposedMedia?> composeMedia(
  BuildContext context, {
  bool status = false,
  String? chatId,
  VoidCallback? onPosition,
  VoidCallback? onCard,
  VoidCallback? onCapsule,
  void Function(ComposedMedia)? onEach,
  Future<void> Function(List<MediaDraft>, String, Schedule)? onScheduled,
  bool schedulable = false,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final container = ProviderScope.containerOf(context);
  final gallery = container.read(galleryProvider);
  final source = await showModalBottomSheet<_Source>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (sheet) {
      // Four to a line.
      final width = (MediaQuery.sizeOf(sheet).width.clamp(0, 640) - 22) / 4;
      Widget tile(_Source value, IconData icon, String label, Color color) =>
          SizedBox(
            width: width,
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Material(
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  color: color,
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
          child: Wrap(
            children: [
              if (gallery != null)
                tile(
                  _Source.gallery,
                  Icons.photo_library,
                  l10n.gallery,
                  const Color(0xFF0B45E6),
                )
              else ...[
                tile(
                  _Source.photo,
                  Icons.photo_library,
                  l10n.mediaPhoto,
                  const Color(0xFF0B45E6),
                ),
                tile(
                  _Source.video,
                  Icons.video_library,
                  l10n.mediaVideo,
                  const Color(0xFF6A1B9A),
                ),
              ],
              // A browser opens the same file window for these.
              if (!kIsWeb) ...[
                tile(
                  _Source.camera,
                  Icons.photo_camera,
                  l10n.mediaCamera,
                  const Color(0xFFFB8C00),
                ),
                tile(
                  _Source.camcorder,
                  Icons.videocam,
                  l10n.mediaCamcorder,
                  const Color(0xFF00897B),
                ),
              ],
              // A status shows pictures, not documents.
              if (!status)
                tile(
                  _Source.file,
                  Icons.insert_drive_file,
                  l10n.mediaDocument,
                  const Color(0xFF455A64),
                ),
              if (onCard != null)
                tile(
                  _Source.card,
                  Icons.poll,
                  l10n.cardTile,
                  const Color(0xFFC2185B),
                ),
              if (onCapsule != null)
                tile(
                  _Source.capsule,
                  Icons.hourglass_top,
                  l10n.capsuleTile,
                  const Color(0xFF5D4037),
                ),
              if (onPosition != null)
                tile(
                  _Source.position,
                  Icons.location_on,
                  l10n.position,
                  const Color(0xFF2E7D32),
                ),
            ],
          ),
        ),
      );
    },
  );
  if (source == null) return null;
  if (source == _Source.position) {
    onPosition!();
    return null;
  }
  if (source == _Source.capsule) {
    onCapsule!();
    return null;
  }
  if (source == _Source.card) {
    onCard!();
    return null;
  }
  if (source == _Source.file) {
    return _composeFile(navigator, messenger, l10n, schedulable);
  }
  final picker = ImagePicker();
  final MediaDraft draft;
  try {
    var video = source == _Source.video || source == _Source.camcorder;
    XFile? file;
    if (source == _Source.gallery) {
      final chosen = await navigator.push(
        MaterialPageRoute<Object>(
          builder: (_) => GalleryScreen(gallery!, multiple: onEach != null),
        ),
      );
      if (chosen == null) return null;
      var several = chosen is List<GalleryItem> ? chosen : null;
      if (several != null && several.length > 1) {
        await _composeSeveral(
          navigator,
          messenger,
          l10n,
          several,
          onEach!,
          onScheduled,
        );
        return null;
      }
      final item = several?.single ?? chosen as GalleryItem;
      video = item.seconds != null;
      file = await item.file();
    } else {
      final camera = source == _Source.camera || source == _Source.camcorder;
      final from = camera ? ImageSource.camera : ImageSource.gallery;
      final store = container.read(accountStoreProvider);
      if (camera && chatId != null) {
        await store.write(pendingCaptureKey, chatId);
      }
      try {
        file = video
            ? await picker.pickVideo(source: from)
            : await picker.pickImage(
                source: from,
                maxWidth: camera ? _cameraSide : null,
                maxHeight: camera ? _cameraSide : null,
              );
      } finally {
        if (camera && chatId != null) await store.delete(pendingCaptureKey);
      }
    }
    if (file == null) return null;
    draft = await _prepare(navigator, l10n, file, video: video);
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
  } on PlatformException catch (error) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error.code.contains('access_denied')
              ? l10n.cameraDenied
              : l10n.mediaUnsupported,
        ),
      ),
    );
    return null;
  } catch (_) {
    // Also a picture too large for the memory of the phone.
    messenger.showSnackBar(SnackBar(content: Text(l10n.mediaUnsupported)));
    return null;
  }
  if (status && (draft.seconds ?? 0) > maxStatusVideoSeconds) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.videoTooLong)));
    return null;
  }
  return navigator.push(
    MaterialPageRoute<ComposedMedia>(
      builder: (_) => _Preview(draft, status: status, schedulable: schedulable),
    ),
  );
}

/// One caption for the lot, then each one made ready and handed over in turn:
/// never all of them in memory at once.
Future<void> _composeSeveral(
  NavigatorState navigator,
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  List<GalleryItem> items,
  void Function(ComposedMedia) onEach,
  Future<void> Function(List<MediaDraft>, String, Schedule)? onScheduled,
) async {
  final chosen = await navigator.push(
    MaterialPageRoute<({String caption, bool later})>(
      builder: (_) => SeveralPreview(items, schedulable: onScheduled != null),
    ),
  );
  if (chosen == null) return;
  final caption = chosen.caption;
  Schedule? schedule;
  if (chosen.later) {
    if (!navigator.mounted) return;
    if (items.length > maxScheduledFiles) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.scheduleThreeAtMost)));
      return;
    }
    schedule = await pickSchedule(navigator.context);
    if (schedule == null) return;
  }
  final kept = <MediaDraft>[];
  var failed = 0;
  var first = true;
  // What tells the receiver to show them as one.
  final album = newId();
  for (final (index, item) in items.indexed) {
    if (!navigator.mounted) return;
    try {
      final file = await item.file();
      if (file == null) {
        failed++;
        continue;
      }
      final draft = await _prepare(
        navigator,
        l10n,
        file,
        video: item.seconds != null,
        step: ' ${index + 1}/${items.length}',
      );
      // Scheduled ones leave together, at their hour.
      if (schedule != null) {
        kept.add(draft);
        continue;
      }
      onEach((
        draft: draft.inAlbum(album),
        caption: first ? caption : '',
        download: false,
        schedule: null,
      ));
      first = false;
    } catch (_) {
      // Too large, unreadable: the others still leave.
      failed++;
    }
  }
  if (failed > 0) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.shareSomeFailed)));
  }
  if (schedule != null && kept.isNotEmpty) {
    await onScheduled!(kept, caption, schedule);
  }
}

/// What was taken just before Android closed the application, if anything.
Future<ComposedMedia?> recoverCapture(BuildContext context) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  final l10n = AppLocalizations.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  try {
    final lost = await ImagePicker().retrieveLostData();
    final file = lost.file;
    if (file == null) return null;
    final draft = await _prepare(
      navigator,
      l10n,
      file,
      video: lost.type == RetrieveType.video,
    );
    return await navigator.push(
      MaterialPageRoute<ComposedMedia>(
        builder: (_) => _Preview(draft, status: false),
      ),
    );
  } catch (_) {
    return null;
  }
}

Future<MediaDraft> _prepare(
  NavigatorState navigator,
  AppLocalizations l10n,
  XFile file, {
  required bool video,
  String step = '',
}) => _whilePreparing(
  navigator,
  '${video ? l10n.preparingVideo : l10n.preparingPhoto}$step',
  (progress) =>
      video ? prepareVideo(file, onProgress: progress) : preparePhoto(file),
);

/// A compression takes a while: says so, over a screen that cannot be left.
Future<T> _whilePreparing<T>(
  NavigatorState navigator,
  String title,
  Future<T> Function(void Function(double)) work,
) async {
  final progress = ValueNotifier<double?>(null);
  final route = DialogRoute<void>(
    context: navigator.context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(title),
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
  bool schedulable,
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
  // 1 to send now, 2 to choose the hour.
  final send = await showDialog<int>(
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
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, 1),
          onLongPress: schedulable ? () => Navigator.pop(context, 2) : null,
          child: Text(l10n.send),
        ),
      ],
    ),
  );
  if (send == null) return null;
  Schedule? schedule;
  if (send == 2) {
    if (!navigator.mounted) return null;
    schedule = await pickSchedule(navigator.context);
    if (schedule == null) return null;
  }
  return (draft: draft, caption: '', download: false, schedule: schedule);
}

class _Preview extends StatefulWidget {
  const _Preview(this.draft, {required this.status, this.schedulable = false});

  final bool schedulable;

  final MediaDraft draft;
  final bool status;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  final _caption = TextEditingController();
  var _download = false;
  var _effect = PhotoEffect.none;
  var _turns = 0;
  var _crop = CropArea.full;
  var _hd = false;
  var _sending = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _sendLater() async {
    if (_sending) return;
    final schedule = await pickSchedule(context);
    if (schedule != null && mounted) await _send(schedule);
  }

  Future<void> _send([Schedule? schedule]) async {
    if (_sending) return;
    var draft = widget.draft;
    final source = draft.source;
    if (source != null &&
        (_hd || _turns != 0 || !_crop.isFull || _effect != PhotoEffect.none)) {
      setState(() => _sending = true);
      final l10n = AppLocalizations.of(context);
      final messenger = ScaffoldMessenger.of(context);
      try {
        draft = await finishPhoto((
          source: source,
          effect: _effect,
          quarterTurns: _turns,
          hd: _hd,
          crop: _crop,
        ));
      } on MediaError catch (error) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              error.problem == MediaProblem.tooLarge
                  ? l10n.mediaTooLarge
                  : l10n.mediaUnsupported,
            ),
          ),
        );
        if (mounted) setState(() => _sending = false);
        return;
      }
    }
    if (!mounted) return;
    Navigator.pop<ComposedMedia>(context, (
      draft: draft,
      caption: _caption.text.trim(),
      download: _download,
      schedule: schedule,
    ));
  }

  Widget _coloured(PhotoEffect effect, Widget child) => effect.matrix == null
      ? child
      : ColorFiltered(
          colorFilter: ColorFilter.matrix(effect.matrix!),
          child: child,
        );

  Future<void> _frame() async {
    final area = await cropPicture(
      context,
      widget.draft.bytes,
      quarterTurns: _turns,
      start: _crop,
    );
    if (area != null && mounted) setState(() => _crop = area);
  }

  /// The photo as it will leave: turned, framed, coloured.
  Widget _photo() {
    final draft = widget.draft;
    final image = _coloured(
      _effect,
      Image.memory(draft.bytes, fit: _crop.isFull ? null : BoxFit.fill),
    );
    final turned = RotatedBox(quarterTurns: _turns, child: image);
    if (_crop.isFull || draft.width == 0 || draft.height == 0) return turned;
    final width = _turns.isOdd ? draft.height : draft.width;
    final height = _turns.isOdd ? draft.width : draft.height;
    final across = _crop.right - _crop.left;
    final down = _crop.bottom - _crop.top;
    return AspectRatio(
      aspectRatio: across * width / (down * height),
      child: LayoutBuilder(
        builder: (context, limits) {
          final whole = Size(limits.maxWidth / across, limits.maxHeight / down);
          return ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: whole.width,
              maxWidth: whole.width,
              minHeight: whole.height,
              maxHeight: whole.height,
              child: Transform.translate(
                offset: Offset(
                  -_crop.left * whole.width,
                  -_crop.top * whole.height,
                ),
                child: turned,
              ),
            ),
          );
        },
      ),
    );
  }

  String _name(AppLocalizations l10n, PhotoEffect effect) => switch (effect) {
    PhotoEffect.none => l10n.effectNone,
    PhotoEffect.vivid => l10n.effectVivid,
    PhotoEffect.warm => l10n.effectWarm,
    PhotoEffect.cool => l10n.effectCool,
    PhotoEffect.mono => l10n.effectMono,
    PhotoEffect.sepia => l10n.effectSepia,
    PhotoEffect.fade => l10n.effectFade,
    PhotoEffect.contrast => l10n.effectContrast,
  };

  Widget _effects(AppLocalizations l10n, ColorScheme brand) => SizedBox(
    height: 92,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      children: [
        for (final effect in PhotoEffect.values)
          Semantics(
            button: true,
            selected: effect == _effect,
            child: InkWell(
              onTap: () => setState(() => _effect = effect),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          width: 2,
                          color: effect == _effect
                              ? brand.primary
                              : Colors.transparent,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _coloured(
                          effect,
                          Image.memory(
                            widget.draft.thumb!,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      _name(l10n, effect),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final brand = Theme.of(context).colorScheme;
    final photo = draft.source != null;
    return Theme(
      data: ThemeData.dark(),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          actions: [
            if (photo) ...[
              IconButton(
                tooltip: l10n.rotate,
                icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
                onPressed: () => setState(() {
                  _turns = (_turns + 1) % 4;
                  _crop = _crop.turned();
                }),
              ),
              IconButton(
                tooltip: l10n.crop,
                icon: const Icon(Icons.crop),
                onPressed: _frame,
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('HD'),
                  tooltip: l10n.hdHint,
                  showCheckmark: false,
                  selected: _hd,
                  selectedColor: brand.primary,
                  onSelected: (value) => setState(() => _hd = value),
                ),
              ),
            ],
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: draft.video
                    ? VideoView(draft.bytes, draft.mime)
                    : Center(child: _photo()),
              ),
              if (_hd)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l10n.hdHint,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              if (photo && draft.thumb != null) _effects(l10n, brand),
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
                        textCapitalization: TextCapitalization.sentences,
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
                      icon: _sending
                          ? SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                color: brand.onPrimary,
                              ),
                            )
                          : const Icon(Icons.send),
                      onPressed: _send,
                      onLongPress: widget.schedulable ? _sendLater : null,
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
