import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/crop.dart';

/// The smallest side of the frame, on screen.
const _smallest = 56.0;

/// Frames the part of [bytes] to keep: drag a corner to resize, the middle to
/// move. With [square], for a profile or group picture. Null when given up.
Future<CropArea?> cropPicture(
  BuildContext context,
  Uint8List bytes, {
  bool square = false,
  int quarterTurns = 0,
  CropArea? start,
}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<CropArea>(
    builder: (_) => CropScreen(
      bytes,
      square: square,
      quarterTurns: quarterTurns,
      start: start,
    ),
  ),
);

class CropScreen extends StatefulWidget {
  const CropScreen(
    this.bytes, {
    this.square = false,
    this.quarterTurns = 0,
    this.start,
    super.key,
  });

  final Uint8List bytes;
  final bool square;
  final int quarterTurns;
  final CropArea? start;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  /// Of the picture as shown.
  Size? _size;
  CropArea? _area;

  /// The corner being dragged (-1 or 1 on each axis), zero to move the frame.
  var _corner = (0, 0);

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    final image = await decodeImageFromList(widget.bytes);
    var size = Size(image.width.toDouble(), image.height.toDouble());
    image.dispose();
    if (widget.quarterTurns.isOdd) size = size.flipped;
    if (!mounted) return;
    setState(() {
      _size = size;
      _area = widget.start ?? _whole(size);
    });
  }

  CropArea _whole(Size size) {
    if (!widget.square) return CropArea.full;
    final side = size.shortestSide;
    final x = (1 - side / size.width) / 2;
    final y = (1 - side / size.height) / 2;
    return CropArea(x, y, 1 - x, 1 - y);
  }

  Rect _rect(CropArea area, Rect box) => Rect.fromLTRB(
    box.left + area.left * box.width,
    box.top + area.top * box.height,
    box.left + area.right * box.width,
    box.top + area.bottom * box.height,
  );

  CropArea _areaOf(Rect rect, Rect box) => CropArea(
    ((rect.left - box.left) / box.width).clamp(0, 1),
    ((rect.top - box.top) / box.height).clamp(0, 1),
    ((rect.right - box.left) / box.width).clamp(0, 1),
    ((rect.bottom - box.top) / box.height).clamp(0, 1),
  );

  void _start(Offset at, Rect box) {
    final rect = _rect(_area!, box);
    // The nearest corner, when the finger is close to it.
    var best = 40.0;
    _corner = (0, 0);
    for (final (x, y) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      final corner = Offset(
        x < 0 ? rect.left : rect.right,
        y < 0 ? rect.top : rect.bottom,
      );
      final distance = (at - corner).distance;
      if (distance < best) {
        best = distance;
        _corner = (x, y);
      }
    }
  }

  void _drag(Offset at, Offset delta, Rect box) {
    final rect = _rect(_area!, box);
    final (x, y) = _corner;
    Rect next;
    if (x == 0) {
      next = rect.shift(
        Offset(
          delta.dx.clamp(box.left - rect.left, box.right - rect.right),
          delta.dy.clamp(box.top - rect.top, box.bottom - rect.bottom),
        ),
      );
    } else {
      // The opposite corner stays where it is.
      final still = Offset(
        x < 0 ? rect.right : rect.left,
        y < 0 ? rect.bottom : rect.top,
      );
      final roomX = x < 0 ? still.dx - box.left : box.right - still.dx;
      final roomY = y < 0 ? still.dy - box.top : box.bottom - still.dy;
      var width = ((at.dx - still.dx) * x)
          .clamp(min(_smallest, roomX), roomX)
          .toDouble();
      var height = ((at.dy - still.dy) * y)
          .clamp(min(_smallest, roomY), roomY)
          .toDouble();
      if (widget.square) {
        width = height = min(max(width, height), min(roomX, roomY));
      }
      next = Rect.fromPoints(still, still + Offset(x * width, y * height));
    }
    setState(() => _area = _areaOf(next, box));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = _size;
    return Theme(
      data: ThemeData.dark(),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text(l10n.crop),
          actions: [
            IconButton(
              tooltip: l10n.done,
              icon: const Icon(Icons.check),
              onPressed: size == null
                  ? null
                  : () => Navigator.pop(context, _area),
            ),
          ],
        ),
        body: SafeArea(
          child: size == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, limits) {
                    // Room around the picture to catch its corners.
                    const margin = 24.0;
                    final room = Size(
                      limits.maxWidth - margin * 2,
                      limits.maxHeight - margin * 2,
                    );
                    final scale = min(
                      room.width / size.width,
                      room.height / size.height,
                    );
                    final box = Rect.fromCenter(
                      center: Offset(limits.maxWidth, limits.maxHeight) / 2,
                      width: size.width * scale,
                      height: size.height * scale,
                    );
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanDown: (d) => _start(d.localPosition, box),
                      onPanUpdate: (d) => _drag(d.localPosition, d.delta, box),
                      child: Stack(
                        children: [
                          Positioned.fromRect(
                            rect: box,
                            child: RotatedBox(
                              quarterTurns: widget.quarterTurns,
                              child: Image.memory(
                                widget.bytes,
                                fit: BoxFit.fill,
                                gaplessPlayback: true,
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: CustomPaint(
                              key: const Key('crop-frame'),
                              painter: _Frame(
                                _rect(_area!, box),
                                round: widget.square,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// Darkens what is left out and marks the corners.
class _Frame extends CustomPainter {
  const _Frame(this.rect, {required this.round});

  final Rect rect;

  /// Shows the circle a profile picture is seen in.
  final bool round;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = Path();
    if (round) {
      hole.addOval(rect);
    } else {
      hole.addRect(rect);
    }
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        hole,
      ),
      Paint()..color = const Color(0x99000000),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white;
    canvas.drawRect(rect, line..strokeWidth = 1.5);
    line.strokeWidth = 5;
    const arm = 22.0;
    for (final (corner, x, y) in [
      (rect.topLeft, 1.0, 1.0),
      (rect.topRight, -1.0, 1.0),
      (rect.bottomLeft, 1.0, -1.0),
      (rect.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(corner.dx + x * arm, corner.dy)
          ..lineTo(corner.dx, corner.dy)
          ..lineTo(corner.dx, corner.dy + y * arm),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_Frame old) => old.rect != rect || old.round != round;
}
