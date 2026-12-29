import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/avatar.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../auth/data/auth_repository.dart';
import '../auth/data/remote_auth_repository.dart';
import '../media/data/gallery.dart';
import '../media/data/crop.dart';
import '../media/presentation/crop_screen.dart';
import '../media/presentation/pick_picture.dart';
import 'account_repository.dart';
import 'failure_message.dart';

/// The photo of an account, asked for once. Null when there is none to see.
final avatarProvider = FutureProvider.family<Uint8List?, String>((
  ref,
  username,
) async {
  if (username.isEmpty) return null;
  final account = ref.watch(accountRepositoryProvider);
  final session = ref.watch(authRepositoryProvider);
  // Photos already seen stay there without a network.
  final kept = session is RemoteAuthRepository ? session.cache : null;
  final key = 'gudvib.avatar.$username';
  try {
    final photo = await account.avatar(username);
    try {
      photo == null ? await kept?.delete(key) : await kept?.put(key, photo);
    } on Exception {
      // Only missing the next time there is no network.
    }
    return photo;
  } on AuthFailure catch (error) {
    if (!error.unreachable) return null;
    try {
      return await kept?.get(key);
    } on Exception {
      return null;
    }
  }
}, retry: (_, _) => null);

/// An [Avatar] showing the person's photo when we may see it.
class PersonAvatar extends ConsumerWidget {
  const PersonAvatar(
    this.username,
    this.name, {
    super.key,
    this.radius = 28,
    this.ring = false,
  });

  final String username;
  final String name;
  final double radius;
  final bool ring;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Avatar(
    name,
    radius: radius,
    ring: ring,
    photo: false,
    image: ref.watch(avatarProvider(username)).value,
  );
}

/// Takes or picks a picture. Null when nothing was chosen.
final pickAvatarProvider =
    Provider<Future<Uint8List?> Function(BuildContext, ImageSource)>(
      (ref) => (context, source) async {
        final file = source == ImageSource.camera
            ? await ImagePicker().pickImage(
                source: source,
                maxWidth: 1600,
                maxHeight: 1600,
              )
            : await pickPicture(
                context,
                ref.read(galleryProvider),
                maxSide: 1600,
              );
        if (file == null) return null;
        final bytes = await file.readAsBytes();
        if (!context.mounted) return null;
        final area = await cropPicture(context, bytes, square: true);
        if (area == null) return null;
        final jpeg = await compute(_cutAvatar, (bytes, area));
        if (jpeg == null) throw const FormatException('not a picture');
        return jpeg;
      },
    );

Uint8List? _cutAvatar((Uint8List, CropArea) cut) => avatarJpeg(cut.$1, cut.$2);

/// A 480 pixel square JPEG under the server's limit, without the camera data
/// (where and when it was taken).
Uint8List? avatarJpeg(Uint8List bytes, [CropArea area = CropArea.full]) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final square = img.copyResizeCropSquare(
    area.apply(img.bakeOrientation(decoded)),
    size: 480,
  );
  square.exif.clear();
  var quality = 82;
  var jpeg = img.encodeJpg(square, quality: quality);
  while (jpeg.length > 100 * 1024 && quality > 30) {
    quality -= 15;
    jpeg = img.encodeJpg(square, quality: quality);
  }
  return jpeg;
}

/// The sheet behind my own photo: camera, gallery or removal.
Future<void> changeAvatar(
  BuildContext context,
  WidgetRef ref,
  String username,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final photo = ref.read(avatarProvider(username)).value;
  final has = photo != null;
  if (photo != null) {
    // First: look at it, or change it.
    final first = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility_outlined),
              title: Text(l10n.viewPhoto),
              onTap: () => Navigator.pop(sheet, 'view'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: Text(l10n.changePhoto),
              onTap: () => Navigator.pop(sheet, 'change'),
            ),
          ],
        ),
      ),
    );
    if (first == null || !context.mounted) return;
    if (first == 'view') {
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
            ),
            body: Center(
              child: InteractiveViewer(
                child: Image.memory(
                  photo,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      );
      return;
    }
  }
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (value, icon, label) in [
            ('camera', Icons.photo_camera, l10n.takePhoto),
            ('gallery', Icons.photo_library, l10n.chooseFromGallery),
            if (has) ('remove', Icons.delete_outline, l10n.removePhoto),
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
  if (choice == null || !context.mounted) return;
  final repository = ref.read(accountRepositoryProvider);
  try {
    if (choice == 'remove') {
      await repository.removeAvatar();
    } else {
      final jpeg = await ref.read(pickAvatarProvider)(
        context,
        choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (jpeg == null || !context.mounted) return;
      await repository.saveAvatar(jpeg);
    }
    ref.invalidate(avatarProvider(username));
  } on AuthFailure catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text(failureMessage(l10n, error.reason))),
    );
  } on Exception {
    messenger.showSnackBar(SnackBar(content: Text(l10n.photoFailed)));
  }
}
