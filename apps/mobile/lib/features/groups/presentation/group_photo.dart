import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/photo_view.dart';
import '../../../l10n/app_localizations.dart';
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
  var quality = 75;
  var photo = base64.encode(img.encodeJpg(square, quality: quality));
  // The server keeps at most this much for a channel.
  while (photo.length > 90000 && quality > 30) {
    quality -= 15;
    photo = base64.encode(img.encodeJpg(square, quality: quality));
  }
  return photo;
}

/// What an administrator may do with the picture of a group or a channel.
/// Returns the new picture, an empty one to remove it, null when unchanged.
Future<String?> changeGroupPhoto(
  BuildContext context,
  WidgetRef ref, {
  Uint8List? current,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  if (current != null) {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, icon, label) in [
              ('view', Icons.visibility_outlined, l10n.viewPhoto),
              ('choose', Icons.photo_library_outlined, l10n.choosePhoto),
              ('remove', Icons.delete_outline, l10n.removePhoto),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.pop(sheet, value),
              ),
          ],
        ),
      ),
    );
    if (action == null) return null;
    if (action == 'remove') return '';
    if (!context.mounted) return null;
    if (action == 'view') {
      await viewPhoto(context, current);
      return null;
    }
  }
  if (!context.mounted) return null;
  try {
    return await ref.read(pickGroupPhotoProvider)(context);
  } on Exception {
    messenger.showSnackBar(SnackBar(content: Text(l10n.photoUnreadable)));
    return null;
  }
}
