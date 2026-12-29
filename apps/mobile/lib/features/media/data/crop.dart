import 'dart:math';

import 'package:image/image.dart' as img;

/// The part of a picture that is kept, as fractions of its sides, on the
/// picture as it is shown (turned the right way).
class CropArea {
  const CropArea(this.left, this.top, this.right, this.bottom);

  static const full = CropArea(0, 0, 1, 1);

  final double left;
  final double top;
  final double right;
  final double bottom;

  bool get isFull => left <= 0 && top <= 0 && right >= 1 && bottom >= 1;

  /// The same part once the picture is turned a quarter clockwise.
  CropArea turned() => CropArea(1 - bottom, left, 1 - top, right);

  img.Image apply(img.Image picture) {
    if (isFull) return picture;
    final x = (left * picture.width).round().clamp(0, picture.width - 1);
    final y = (top * picture.height).round().clamp(0, picture.height - 1);
    return img.copyCrop(
      picture,
      x: x,
      y: y,
      width: min(
        max(1, ((right - left) * picture.width).round()),
        picture.width - x,
      ),
      height: min(
        max(1, ((bottom - top) * picture.height).round()),
        picture.height - y,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CropArea &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);
}
