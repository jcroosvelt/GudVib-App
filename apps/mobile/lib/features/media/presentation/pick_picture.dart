// One picture, for a profile, a group or a wallpaper.
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/gallery.dart';
import 'gallery_screen.dart';

/// Chosen in the gallery inside the application, no side longer than
/// [maxSide]. Where the application cannot list the photos, as in a browser, the
/// window of the system. Null when nothing was chosen.
Future<XFile?> pickPicture(
  BuildContext context,
  GallerySource? gallery, {
  required int maxSide,
  int quality = 90,
}) async {
  if (gallery == null) {
    return ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: maxSide.toDouble(),
      maxHeight: maxSide.toDouble(),
      imageQuality: quality,
    );
  }
  final item = await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<GalleryItem>(
      builder: (_) => GalleryScreen(gallery, photosOnly: true),
    ),
  );
  if (item == null) return null;
  final picture = await item.picture(maxSide, quality: quality);
  if (picture == null) throw const FormatException('not a picture');
  return picture;
}
