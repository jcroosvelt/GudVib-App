import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../../media/data/crop.dart';
import '../../media/data/gallery.dart';
import '../../media/presentation/crop_screen.dart';
import '../../media/presentation/pick_picture.dart';

/// Picks a picture in the gallery and makes it small enough to travel inside an
/// encrypted message. Null when nothing was chosen.
final pickGroupPhotoProvider = Provider<Future<String?> Function(BuildContext)>(
  (ref) => (context) async {
    final file = await pickPicture(
      context,
      ref.read(galleryProvider),
      maxSide: 1024,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (!context.mounted) return null;
    final area = await cropPicture(context, bytes, square: true);
    if (area == null) return null;
    final photo = await compute(_cutGroupPhoto, (bytes, area));
    if (photo == null) throw const FormatException('not a picture');
    return photo;
  },
);

String? _cutGroupPhoto((Uint8List, CropArea) cut) =>
    squarePhoto(cut.$1, cut.$2);

/// A 320 pixel square JPEG, base64. Re-encoding also drops where and when the
/// picture was taken.
String? squarePhoto(Uint8List bytes, [CropArea area = CropArea.full]) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final square = img.copyResizeCropSquare(
    area.apply(img.bakeOrientation(decoded)),
    size: 320,
  );
  square.exif.clear();
  return base64.encode(img.encodeJpg(square, quality: 75));
}
