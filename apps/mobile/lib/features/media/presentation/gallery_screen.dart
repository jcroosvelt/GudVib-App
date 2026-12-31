import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/gallery.dart';

/// As many as one sending may hold.
const maxPicked = 30;

/// Null until several are being chosen.
typedef _Picked = ValueNotifier<List<GalleryItem>?>;

/// Pops the chosen [GalleryItem], or a list of them when [multiple] allows
/// several and several were asked for.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen(
    this.source, {
    super.key,
    this.photosOnly = false,
    this.multiple = false,
  });

  final GallerySource source;

  /// A long press, or the button on top, then chooses several.
  final bool multiple;

  /// For a profile photo or a wallpaper, where a video cannot go.
  final bool photosOnly;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  bool? _allowed;
  final _Picked _picked = ValueNotifier(null);

  @override
  void dispose() {
    _picked.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    var allowed = false;
    try {
      allowed = await widget.source.allow();
    } on Exception {
      // Said below.
    }
    if (mounted) setState(() => _allowed = allowed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final allowed = _allowed == true;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.gallery),
          actions: [if (widget.multiple && allowed) _SeveralButton(_picked)],
          bottom: allowed
              ? TabBar(
                  tabs: [
                    Tab(text: l10n.sharedPhotos),
                    Tab(text: l10n.galleryAlbums),
                  ],
                )
              : null,
        ),
        bottomNavigationBar: widget.multiple ? _PickedBar(_picked) : null,
        body: switch (_allowed) {
          null => const Center(child: CircularProgressIndicator()),
          false => _Message(
            l10n.galleryRefused,
            action: FilledButton(
              onPressed: widget.source.openSettings,
              child: Text(l10n.openSettings),
            ),
          ),
          true => TabBarView(
            children: [
              _Grid(
                widget.source,
                photosOnly: widget.photosOnly,
                picked: widget.multiple ? _picked : null,
              ),
              _Albums(
                widget.source,
                photosOnly: widget.photosOnly,
                picked: widget.multiple ? _picked : null,
              ),
            ],
          ),
        },
      ),
    );
  }
}

class _SeveralButton extends StatelessWidget {
  const _SeveralButton(this.picked);

  final _Picked picked;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: picked,
    builder: (context, chosen, _) => IconButton(
      tooltip: AppLocalizations.of(context).gallerySeveral,
      isSelected: chosen != null,
      icon: const Icon(Icons.library_add_check_outlined),
      selectedIcon: const Icon(Icons.library_add_check),
      onPressed: () => picked.value = chosen == null ? const [] : null,
    ),
  );
}

/// Sends what has been chosen; absent until something is.
class _PickedBar extends StatelessWidget {
  const _PickedBar(this.picked);

  final _Picked picked;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: picked,
    builder: (context, chosen, _) => chosen == null || chosen.isEmpty
        ? const SizedBox.shrink()
        : SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                icon: const Icon(Icons.send),
                label: Text(
                  '${AppLocalizations.of(context).send} (${chosen.length})',
                ),
                onPressed: () =>
                    Navigator.pop<Object>(context, List.of(chosen)),
              ),
            ),
          ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Text(text, textAlign: TextAlign.center),
          ?action,
        ],
      ),
    ),
  );
}

/// The pictures of the phone, or of one album, loaded while scrolling.
class _Grid extends StatefulWidget {
  const _Grid(this.source, {required this.photosOnly, this.album, this.picked});

  final _Picked? picked;

  final GallerySource source;
  final bool photosOnly;
  final String? album;

  @override
  State<_Grid> createState() => _GridState();
}

class _GridState extends State<_Grid> with AutomaticKeepAliveClientMixin {
  final _items = <GalleryItem>[];
  final _scroll = ScrollController();
  var _page = 0;
  var _loading = false;
  var _ended = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) _more();
    });
    _more();
  }

  Future<void> _more() async {
    if (_loading || _ended) return;
    _loading = true;
    try {
      final next = await widget.source.page(
        _page++,
        photosOnly: widget.photosOnly,
        album: widget.album,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(next);
        _ended = next.isEmpty;
      });
    } on Exception {
      if (mounted) setState(() => _ended = true);
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_ended && _items.isEmpty) {
      return _Message(AppLocalizations.of(context).galleryEmpty);
    }
    return GridView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(3),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 140,
        mainAxisSpacing: 3,
        crossAxisSpacing: 3,
      ),
      itemCount: _items.length,
      itemBuilder: (context, index) => _Tile(_items[index], widget.picked),
    );
  }
}

/// The folders of the phone, by their newest picture.
class _Albums extends StatefulWidget {
  const _Albums(this.source, {required this.photosOnly, this.picked});

  final _Picked? picked;

  final GallerySource source;
  final bool photosOnly;

  @override
  State<_Albums> createState() => _AlbumsState();
}

class _AlbumsState extends State<_Albums> with AutomaticKeepAliveClientMixin {
  late final Future<List<GalleryAlbum>> _albums = widget.source.albums(
    photosOnly: widget.photosOnly,
  );

  @override
  bool get wantKeepAlive => true;

  Future<void> _open(GalleryAlbum album) async {
    final navigator = Navigator.of(context);
    final item = await navigator.push(
      MaterialPageRoute<Object>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(album.name)),
          bottomNavigationBar: widget.picked == null
              ? null
              : _PickedBar(widget.picked!),
          body: _Grid(
            widget.source,
            photosOnly: widget.photosOnly,
            album: album.id,
            picked: widget.picked,
          ),
        ),
      ),
    );
    // Chosen there: the gallery closes with it.
    if (item != null) navigator.pop(item);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder(
      future: _albums,
      builder: (context, snapshot) {
        final albums = snapshot.data;
        if (albums == null) {
          return snapshot.hasError
              ? _Message(l10n.galleryEmpty)
              : const Center(child: CircularProgressIndicator());
        }
        if (albums.isEmpty) return _Message(l10n.galleryEmpty);
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 200,
            mainAxisSpacing: 14,
            crossAxisSpacing: 12,
            childAspectRatio: 0.8,
          ),
          itemCount: albums.length,
          itemBuilder: (context, index) {
            final album = albums[index];
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _open(album),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox.expand(
                        child: album.cover == null
                            ? const ColoredBox(color: Color(0x22808080))
                            : _Thumbnail(album.cover!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${album.count}',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _Thumbnail extends StatefulWidget {
  const _Thumbnail(this.item);

  final GalleryItem item;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  late final Future<Uint8List?> _thumb = widget.item.thumbnail();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _thumb,
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      return bytes == null
          ? const ColoredBox(color: Color(0x22808080))
          : Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
    },
  );
}

class _Tile extends StatelessWidget {
  const _Tile(this.item, this.picked);

  final GalleryItem item;
  final _Picked? picked;

  /// Chosen or not any more; no more than [maxPicked].
  void _toggle() {
    final chosen = picked!.value ?? const [];
    final without = [
      for (final other in chosen)
        if (other.id != item.id) other,
    ];
    if (without.length < chosen.length) {
      picked!.value = without;
    } else if (chosen.length < maxPicked) {
      picked!.value = [...chosen, item];
    }
  }

  @override
  Widget build(BuildContext context) => picked == null
      ? _tile(context, null)
      : ValueListenableBuilder(
          valueListenable: picked!,
          builder: (context, chosen, _) => _tile(context, chosen),
        );

  Widget _tile(BuildContext context, List<GalleryItem>? chosen) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final seconds = item.seconds;
    // Its place in the order of sending, from 1; 0 when not chosen.
    final place =
        (chosen?.indexWhere((other) => other.id == item.id) ?? -1) + 1;
    return Semantics(
      button: true,
      selected: place > 0,
      label: seconds == null ? l10n.mediaPhoto : l10n.mediaVideo,
      child: InkWell(
        onTap: () =>
            chosen == null ? Navigator.pop<Object>(context, item) : _toggle(),
        onLongPress: picked == null ? null : _toggle,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Thumbnail(item),
            if (place > 0)
              ColoredBox(color: scheme.primary.withValues(alpha: 0.3)),
            if (chosen != null)
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: place > 0 ? scheme.primary : Colors.black38,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: place == 0
                      ? null
                      : Text(
                          '$place',
                          style: TextStyle(
                            color: scheme.onPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            if (seconds != null)
              Positioned(
                left: 6,
                bottom: 4,
                child: Text(
                  '▶ ${seconds ~/ 60}:'
                  '${(seconds % 60).toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    shadows: [Shadow(blurRadius: 4)],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What is about to leave together, with one caption for the lot. Pops the
/// caption, or nothing when given up.
class SeveralPreview extends StatefulWidget {
  const SeveralPreview(this.items, {this.schedulable = false, super.key});

  final List<GalleryItem> items;

  /// A long press on send then chooses an hour.
  final bool schedulable;

  @override
  State<SeveralPreview> createState() => _SeveralPreviewState();
}

class _SeveralPreviewState extends State<SeveralPreview> {
  final _caption = TextEditingController();

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('${l10n.gallery} (${widget.items.length})')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(3),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                ),
                itemCount: widget.items.length,
                itemBuilder: (context, index) => Stack(
                  fit: StackFit.expand,
                  children: [
                    _Thumbnail(widget.items[index]),
                    if (widget.items[index].seconds != null)
                      const Center(
                        child: Icon(
                          Icons.play_circle_fill,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _caption,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 3,
                      maxLength: 1000,
                      decoration: InputDecoration(
                        hintText: l10n.addCaption,
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onLongPress: widget.schedulable
                        ? () => Navigator.pop(context, (
                            caption: _caption.text.trim(),
                            later: true,
                          ))
                        : null,
                    child: IconButton.filled(
                      icon: Icon(Icons.send, semanticLabel: l10n.send),
                      onPressed: () => Navigator.pop(context, (
                        caption: _caption.text.trim(),
                        later: false,
                      )),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
