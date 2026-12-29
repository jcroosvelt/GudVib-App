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
  final _items = <GalleryItem>[];
  final _scroll = ScrollController();
  bool? _allowed;
  var _page = 0;
  var _loading = false;
  var _ended = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) _more();
    });
    _start();
  }

  Future<void> _start() async {
    var allowed = false;
    try {
      allowed = await widget.source.allow();
    } on Exception {
      // Said below.
    }
    if (!mounted) return;
    setState(() => _allowed = allowed);
    if (allowed) await _more();
  }

  Future<void> _more() async {
    if (_loading || _ended || _allowed != true) return;
    _loading = true;
    try {
      final next = await widget.source.page(
        _page++,
        photosOnly: widget.photosOnly,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(next);
        _ended = next.isEmpty;
      });
    } on Exception {
      _ended = true;
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _message(String text, {Widget? action}) => Center(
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.gallery)),
      body: switch (_allowed) {
        null => const Center(child: CircularProgressIndicator()),
        false => _message(
          l10n.galleryRefused,
          action: FilledButton(
            onPressed: widget.source.openSettings,
            child: Text(l10n.openSettings),
          ),
        ),
        true when _ended && _items.isEmpty => _message(l10n.galleryEmpty),
        true => GridView.builder(
          controller: _scroll,
          padding: const EdgeInsets.all(3),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 140,
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
          ),
          itemCount: _items.length,
          itemBuilder: (context, index) => _Tile(_items[index]),
        ),
      },
    );
  }
}

class _Tile extends StatefulWidget {
  const _Tile(this.item);

  final GalleryItem item;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  late final Future<Uint8List?> _thumb = widget.item.thumbnail();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final seconds = widget.item.seconds;
    return Semantics(
      button: true,
      label: seconds == null ? l10n.mediaPhoto : l10n.mediaVideo,
      child: InkWell(
        onTap: () => Navigator.pop(context, widget.item),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0x22808080)),
            FutureBuilder(
              future: _thumb,
              builder: (context, snapshot) {
                final bytes = snapshot.data;
                return bytes == null
                    ? const SizedBox()
                    : Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      );
              },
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
