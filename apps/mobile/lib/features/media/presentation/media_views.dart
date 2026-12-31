import '../../../core/network/connection.dart';
import '../../settings/preferences.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

// Photos and videos once sent: in a conversation, and full screen.
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/app_localizations.dart';
import '../../account/failure_message.dart';
import '../../auth/data/auth_repository.dart';
import '../data/media_models.dart';
import '../data/media_platform.dart';
import '../data/media_source.dart';

typedef MediaLoader = Future<Uint8List?> Function();

/// The file, or why it is not there, over [waiting] while it comes.
class LoadedMedia extends StatefulWidget {
  const LoadedMedia({
    super.key,
    required this.load,
    required this.builder,
    this.waiting,
  });

  final MediaLoader load;
  final Widget Function(Uint8List bytes) builder;
  final Widget? waiting;

  @override
  State<LoadedMedia> createState() => _LoadedMediaState();
}

class _LoadedMediaState extends State<LoadedMedia> {
  late var _bytes = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _bytes,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      if (bytes != null) return widget.builder(bytes);
      final l10n = AppLocalizations.of(context);
      final done = snapshot.connectionState == ConnectionState.done;
      final error = snapshot.error;
      return Stack(
        alignment: Alignment.center,
        fit: StackFit.passthrough,
        children: [
          ?widget.waiting,
          Center(
            child: !done
                ? const CircularProgressIndicator(color: Colors.white)
                : Material(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => setState(() => _bytes = widget.load()),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          error is AuthFailure
                              ? failureMessage(l10n, error.reason)
                              : l10n.mediaGone,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      );
    },
  );
}

/// Plays a video held in memory. [controls] adds pause and a progress line.
class VideoView extends StatefulWidget {
  const VideoView(
    this.bytes,
    this.mime, {
    super.key,
    this.controls = true,
    this.onEnded,
  }) : open = null;

  /// Plays from what [open] gives, such as a file still downloading.
  const VideoView.playing(this.open, {super.key})
    : bytes = null,
      mime = '',
      controls = true,
      onEnded = null;

  final Future<Playback> Function()? open;

  final Uint8List? bytes;
  final String mime;
  final bool controls;
  final VoidCallback? onEnded;

  @override
  State<VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<VideoView> {
  Playback? _playback;
  var _failed = false;
  var _ended = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final playback = widget.open == null
        ? await videoFromBytes(widget.bytes!, widget.mime)
        : await widget.open!();
    if (!mounted) return playback.dispose();
    try {
      await playback.controller.initialize();
      playback.controller.addListener(_watch);
      await playback.controller.play();
    } on Exception {
      _failed = true;
    }
    if (!mounted) return playback.dispose();
    setState(() => _playback = playback);
  }

  void _watch() {
    final value = _playback?.controller.value;
    if (value == null || _ended || !value.isCompleted) return;
    _ended = true;
    widget.onEnded?.call();
  }

  void _toggle() {
    final controller = _playback!.controller;
    controller.value.isPlaying ? controller.pause() : controller.play();
  }

  @override
  void dispose() {
    _playback?.controller.removeListener(_watch);
    _playback?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_failed) {
      return Center(
        child: Text(
          l10n.mediaUnsupported,
          style: const TextStyle(color: Colors.white),
        ),
      );
    }
    final controller = _playback?.controller;
    if (controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    final picture = Center(
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: VideoPlayer(controller),
      ),
    );
    if (!widget.controls) return picture;
    return Column(
      children: [
        Expanded(child: picture),
        ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) => IconButton(
            tooltip: value.isPlaying ? l10n.pause : l10n.play,
            color: Colors.white,
            iconSize: 40,
            icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
            onPressed: _toggle,
          ),
        ),
        VideoProgressIndicator(controller, allowScrubbing: true),
      ],
    );
  }
}

/// A photo or video of a conversation, as the viewer shows it.
typedef ViewerItem = ({
  MediaRef media,
  MediaLoader load,
  String caption,
  Future<MediaSource?> Function()? source,
});

/// A photo or a video alone on the screen, with the means to keep it. Among
/// others, a touch on a side goes to the previous or the next one.
class MediaViewer extends StatefulWidget {
  const MediaViewer(
    this.media,
    this.load, {
    super.key,
    this.caption = '',
    this.source,
    this.around = const [],
  });

  /// For a video: reads it while it downloads, when possible.
  final Future<MediaSource?> Function()? source;

  final MediaRef media;
  final MediaLoader load;
  final String caption;

  /// All those of the conversation, oldest first, this one among them.
  final List<ViewerItem> around;

  @override
  State<MediaViewer> createState() => _MediaViewerState();
}

class _MediaViewerState extends State<MediaViewer> {
  late var _at = widget.around.indexWhere((i) => i.media.id == widget.media.id);

  ViewerItem get _shown => _at < 0
      ? (
          media: widget.media,
          load: widget.load,
          caption: widget.caption,
          source: widget.source,
        )
      : widget.around[_at];

  Future<void> _save(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final item = _shown;
    var saved = false;
    try {
      final bytes = await item.load();
      if (bytes != null) saved = await saveToDevice(bytes, item.media.mime);
    } on AuthFailure {
      // Said below.
    }
    messenger.showSnackBar(
      SnackBar(content: Text(saved ? l10n.mediaSaved : l10n.mediaNotSaved)),
    );
  }

  /// One side of the screen, above the controls of a video.
  Widget _side(Alignment side, String label, int to) => Positioned.fill(
    bottom: 110,
    child: FractionallySizedBox(
      alignment: side,
      widthFactor: 0.22,
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => setState(() => _at = to),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final item = _shown;
    final media = item.media;
    final sides =
        _at >= 0 &&
        ProviderScope.containerOf(
          context,
          listen: false,
        ).read(preferencesProvider).tapForNext;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: l10n.save,
            icon: const Icon(Icons.download),
            onPressed: () => _save(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  KeyedSubtree(
                    key: ValueKey(media.id),
                    child: media.video && item.source != null
                        ? _Streamed(item.source!, item.load, media.mime)
                        : LoadedMedia(
                            load: item.load,
                            builder: (bytes) => media.video
                                ? VideoView(bytes, media.mime)
                                : InteractiveViewer(
                                    maxScale: 5,
                                    child: Center(child: Image.memory(bytes)),
                                  ),
                          ),
                  ),
                  if (sides && _at > 0)
                    _side(Alignment.centerLeft, l10n.previousMedia, _at - 1),
                  if (sides && _at < widget.around.length - 1)
                    _side(Alignment.centerRight, l10n.nextMedia, _at + 1),
                ],
              ),
            ),
            if (item.caption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  item.caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A photo in a bubble. One that is not on this device yet is downloaded on
/// sight only if the choices allow it on this network, otherwise on a touch.
class _Picture extends StatefulWidget {
  const _Picture(
    this.media,
    this.load,
    this.held, {
    required this.preview,
    super.key,
  });

  final MediaRef media;
  final MediaLoader load;

  /// Whether the file is on this device; null when it always is, or comes.
  final Future<bool> Function()? held;
  final Widget preview;

  @override
  State<_Picture> createState() => _PictureState();
}

/// A photo loads by itself unless the person chose otherwise; a video only when
/// opened. What is not on this device has its size at the bottom right, touched
/// to bring it in without opening it.
class _PictureState extends State<_Picture> {
  var _shown = false;
  var _offered = false;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _decide();
  }

  Future<void> _decide() async {
    var shown = true;
    var offered = false;
    final held = widget.held;
    if (held != null) {
      final container = ProviderScope.containerOf(context, listen: false);
      try {
        if (await held()) {
          // Nothing to bring in.
        } else if (widget.media.video) {
          offered = true;
        } else {
          final network = await container.read(networkProvider)();
          shown =
              container
                  .read(preferencesProvider)
                  .downloadsOn(network)
                  ?.allows(widget.media) ??
              false;
          offered = !shown;
        }
      } on Exception {
        // Loading says what is wrong.
      }
    }
    if (mounted) {
      setState(() {
        _shown = shown;
        _offered = offered;
      });
    }
  }

  Future<void> _fetch() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    String? problem;
    try {
      if (await widget.load() == null) problem = l10n.mediaGone;
    } on AuthFailure catch (error) {
      problem = failureMessage(l10n, error.reason);
    } on Exception {
      problem = l10n.mediaGone;
    }
    if (problem != null) {
      messenger.showSnackBar(SnackBar(content: Text(problem)));
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (problem == null) {
        _offered = false;
        _shown = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.media;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (media.video) ...[
          widget.preview,
          const Icon(Icons.play_circle_fill, color: Colors.white, size: 56),
          Positioned(
            left: 8,
            bottom: 6,
            child: Text(
              media.label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ] else if (_shown)
          LoadedMedia(
            load: widget.load,
            waiting: widget.preview,
            builder: (bytes) => Image.memory(
              bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              cacheWidth: 690,
            ),
          )
        else
          widget.preview,
        if (_offered)
          Positioned(
            right: 6,
            bottom: 6,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _fetch,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    if (_busy)
                      const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    else
                      Icon(
                        Icons.download,
                        size: 18,
                        color: Colors.white,
                        semanticLabel: AppLocalizations.of(context).download,
                      ),
                    Text(
                      fileSize(media.size),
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
      ],
    );
  }
}

/// Inside a bubble. A photo loads when shown, a video when opened.
class MediaContent extends StatelessWidget {
  const MediaContent(
    this.media,
    this.load, {
    super.key,
    this.caption = '',
    this.captionColor,
    this.source,
    this.held,
    this.around,
  });

  /// The other photos and videos, to go from one to the next.
  final List<ViewerItem> Function()? around;

  final Future<MediaSource?> Function()? source;

  /// Whether the file is on this device, for photos that wait to be asked.
  final Future<bool> Function()? held;

  final Color? captionColor;

  final MediaRef media;
  final MediaLoader load;
  final String caption;

  @override
  Widget build(BuildContext context) {
    if (media.file) return _FileContent(media, load, color: captionColor);
    final ratio = media.width == 0 || media.height == 0
        ? 16 / 9
        : (media.width / media.height).clamp(0.6, 1.8);
    final thumb = media.thumbBytes;
    final preview = thumb == null
        ? const ColoredBox(color: Color(0xFF1B2340))
        : Image.memory(thumb, fit: BoxFit.cover, gaplessPlayback: true);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: media.video
                ? AppLocalizations.of(context).mediaVideo
                : AppLocalizations.of(context).mediaPhoto,
            child: GestureDetector(
              onTap: () {
                final streams =
                    held == null ||
                    ProviderScope.containerOf(
                      context,
                      listen: false,
                    ).read(preferencesProvider).streamVideos;
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MediaViewer(
                      media,
                      load,
                      caption: caption,
                      source: streams ? source : null,
                      around: around?.call() ?? const [],
                    ),
                  ),
                );
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 230,
                  child: AspectRatio(
                    aspectRatio: ratio.toDouble(),
                    child: _Picture(
                      key: ValueKey(media.id),
                      media,
                      load,
                      held,
                      preview: preview,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (caption.isNotEmpty)
            SizedBox(
              width: 230,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(caption, style: TextStyle(color: captionColor)),
              ),
            ),
        ],
      ),
    );
  }
}

/// While it downloads if this device can, whole otherwise.
class _Streamed extends StatefulWidget {
  const _Streamed(this.source, this.load, this.mime);

  final Future<MediaSource?> Function() source;
  final MediaLoader load;
  final String mime;

  @override
  State<_Streamed> createState() => _StreamedState();
}

class _StreamedState extends State<_Streamed> {
  late final Future<Playback?> _streamed = _open();

  Future<Playback?> _open() async {
    try {
      final source = await widget.source();
      return source == null ? null : await videoFromSource(source);
    } on Exception {
      // Read whole instead, which says what is wrong.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _streamed,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(
          child: CircularProgressIndicator(color: Colors.white),
        );
      }
      final playback = snapshot.data;
      return playback != null
          ? VideoView.playing(() async => playback)
          : LoadedMedia(
              load: widget.load,
              builder: (bytes) => VideoView(bytes, widget.mime),
            );
    },
  );
}

/// A document in a bubble: touched, it is downloaded and saved.
class _FileContent extends StatefulWidget {
  const _FileContent(this.media, this.load, {this.color});

  final MediaRef media;
  final MediaLoader load;
  final Color? color;

  @override
  State<_FileContent> createState() => _FileContentState();
}

class _FileContentState extends State<_FileContent> {
  var _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String? said;
    try {
      final bytes = await widget.load();
      if (bytes == null) {
        said = l10n.mediaGone;
      } else if (await saveFileToDevice(
        bytes,
        widget.media.name!,
        widget.media.mime,
      )) {
        said = l10n.fileSaved;
      }
    } on AuthFailure catch (error) {
      said = failureMessage(l10n, error.reason);
    }
    if (said != null) messenger.showSnackBar(SnackBar(content: Text(said)));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: _save,
        child: SizedBox(
          width: 230,
          child: Row(
            spacing: 10,
            children: [
              _busy
                  ? SizedBox.square(
                      dimension: 30,
                      child: CircularProgressIndicator(color: color),
                    )
                  : Icon(Icons.insert_drive_file, size: 34, color: color),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.media.name!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      fileSize(widget.media.size),
                      style: TextStyle(color: color, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.download, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
