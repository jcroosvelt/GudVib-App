import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/gallery.dart';

/// Pops the chosen [GalleryItem].
class GalleryScreen extends StatefulWidget {
  const GalleryScreen(this.source, {super.key, this.photosOnly = false});

  final GallerySource source;

  /// For a profile photo or a wallpaper, where a video cannot go.
  final bool photosOnly;

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  bool? _allowed;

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
          bottom: allowed
              ? TabBar(
                  tabs: [
                    Tab(text: l10n.sharedPhotos),
                    Tab(text: l10n.galleryAlbums),
                  ],
                )
              : null,
        ),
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
              _Grid(widget.source, photosOnly: widget.photosOnly),
              _Albums(widget.source, photosOnly: widget.photosOnly),
            ],
          ),
        },
      ),
    );
  }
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
  const _Grid(this.source, {required this.photosOnly, this.album});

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
      itemBuilder: (context, index) => _Tile(_items[index]),
    );
  }
}

/// The folders of the phone, by their newest picture.
class _Albums extends StatefulWidget {
  const _Albums(this.source, {required this.photosOnly});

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
      MaterialPageRoute<GalleryItem>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(album.name)),
          body: _Grid(
            widget.source,
            photosOnly: widget.photosOnly,
            album: album.id,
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
  const _Tile(this.item);

  final GalleryItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final seconds = item.seconds;
    return Semantics(
      button: true,
      label: seconds == null ? l10n.mediaPhoto : l10n.mediaVideo,
      child: InkWell(
        onTap: () => Navigator.pop(context, item),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Thumbnail(item),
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
