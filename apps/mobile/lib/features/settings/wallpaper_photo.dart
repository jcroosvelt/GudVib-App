import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/blob_store.dart';
import '../auth/data/session_store.dart';
import '../media/data/gallery.dart';
import '../media/presentation/pick_picture.dart';

/// The chosen photos stay on this device, encrypted; none is ever sent.
final wallpaperBlobsProvider = Provider<BlobStore>(
  (ref) => deviceBlobs(const SecureSessionStore()),
);

/// Empty name: the photo of all conversations; otherwise that of one.
String wallpaperBlob(String chat) =>
    chat.isEmpty ? 'wallpaper' : 'wallpaper.$chat';

final wallpaperPhotoProvider = FutureProvider.family<Uint8List?, String>((
  ref,
  chat,
) async {
  try {
    return await ref.watch(wallpaperBlobsProvider).get(wallpaperBlob(chat));
  } on Exception {
    return null;
  }
}, retry: (_, _) => null);

/// Picks a gallery picture at screen size. Null when nothing was chosen.
final pickWallpaperProvider =
    Provider<Future<Uint8List?> Function(BuildContext)>(
      (ref) => (context) async {
        final file = await pickPicture(
          context,
          ref.read(galleryProvider),
          maxSide: 2400,
          quality: 80,
        );
        return file?.readAsBytes();
      },
    );
