// The effects offered on a photo. The same matrices colour the preview on the
// screen and the pixels of the picture that is sent.

/// Colour matrices as `ColorFilter.matrix` reads them: four rows of red, green,
/// blue, opacity and an offset out of 255.
enum PhotoEffect {
  none(null),
  vivid([
    1.35, -0.25, -0.10, 0, 0, //
    -0.10, 1.20, -0.10, 0, 0,
    -0.10, -0.25, 1.35, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  warm([
    1.10, 0, 0, 0, 12, //
    0, 1.02, 0, 0, 4,
    0, 0, 0.88, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  cool([
    0.90, 0, 0, 0, 0, //
    0, 1.00, 0, 0, 2,
    0, 0, 1.12, 0, 12,
    0, 0, 0, 1, 0,
  ]),
  mono([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  sepia([
    0.393, 0.769, 0.189, 0, 0, //
    0.349, 0.686, 0.168, 0, 0,
    0.272, 0.534, 0.131, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  fade([
    0.85, 0.05, 0.05, 0, 28, //
    0.05, 0.85, 0.05, 0, 28,
    0.05, 0.05, 0.85, 0, 32,
    0, 0, 0, 1, 0,
  ]),
  contrast([
    1.35, 0, 0, 0, -45, //
    0, 1.35, 0, 0, -45,
    0, 0, 1.35, 0, -45,
    0, 0, 0, 1, 0,
  ]);

  const PhotoEffect(this.matrix);

  /// Null: the picture as it is.
  final List<double>? matrix;
}
