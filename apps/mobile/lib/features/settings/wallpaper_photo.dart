import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/storage/blob_store.dart';
import '../auth/data/session_store.dart';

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
final pickWallpaperProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 2400,
      imageQuality: 80,
    );
    return file?.readAsBytes();
  },
);
