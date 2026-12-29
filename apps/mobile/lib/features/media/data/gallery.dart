// The photos and videos of the phone, shown inside the application.
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart';

/// One photo or video of the phone.
abstract class GalleryItem {
  /// Set for videos only.
  int? get seconds;

  Future<Uint8List?> thumbnail();

  /// The file itself, or a JPEG copy of a photo in a format not read here.
  Future<XFile?> file();

  /// A JPEG copy of a photo, no side longer than [maxSide].
  Future<XFile?> picture(int maxSide, {int quality = 90});
}

abstract class GallerySource {
  /// Asks for access; false when refused.
  Future<bool> allow();

  /// The newest first; an empty page ends the list.
  Future<List<GalleryItem>> page(int page, {bool photosOnly = false});

  /// To change a refusal, or which photos were shared.
  Future<void> openSettings();
}

class _Asset implements GalleryItem {
  _Asset(this._asset);

  final AssetEntity _asset;

  @override
  int? get seconds => _asset.type == AssetType.video ? _asset.duration : null;

  @override
  Future<Uint8List?> thumbnail() =>
      _asset.thumbnailDataWithSize(const ThumbnailSize.square(300));

  @override
  Future<XFile?> picture(int maxSide, {int quality = 90}) async {
    final size = _asset.orientatedSize;
    final longest = max(size.width, size.height);
    final scale = longest > maxSide ? maxSide / longest : 1.0;
    final bytes = await _asset.thumbnailDataWithSize(
      longest > 0
          ? ThumbnailSize(
              (size.width * scale).round(),
              (size.height * scale).round(),
            )
          : ThumbnailSize.square(maxSide),
      quality: quality,
    );
    return bytes == null ? null : XFile.fromData(bytes, mimeType: 'image/jpeg');
  }

  @override
  Future<XFile?> file() async {
    final mime = await _asset.mimeTypeAsync;
    if (seconds == null &&
        !const ['image/jpeg', 'image/png', 'image/webp'].contains(mime)) {
      // HEIC and the like: the system makes the JPEG.
      // At its full size, so that HD still means something.
      final bytes = await _asset.thumbnailDataWithSize(
        ThumbnailSize(_asset.width, _asset.height),
        quality: 100,
      );
      return bytes == null
          ? null
          : XFile.fromData(bytes, mimeType: 'image/jpeg');
    }
    final file = await _asset.file;
    return file == null ? null : XFile(file.path, mimeType: mime);
  }
}

class _PhoneGallery implements GallerySource {
  AssetPathEntity? _all;

  @override
  Future<bool> allow() async =>
      (await PhotoManager.requestPermissionExtend()).hasAccess;

  @override
  Future<List<GalleryItem>> page(int page, {bool photosOnly = false}) async {
    if (page == 0 || _all == null) {
      final albums = await PhotoManager.getAssetPathList(
        type: photosOnly ? RequestType.image : RequestType.common,
        onlyAll: true,
        filterOption: FilterOptionGroup(orders: [const OrderOption()]),
      );
      _all = albums.firstOrNull;
    }
    final assets = await _all?.getAssetListPaged(page: page, size: 90);
    return [for (final asset in assets ?? <AssetEntity>[]) _Asset(asset)];
  }

  @override
  Future<void> openSettings() => PhotoManager.openSetting();
}

/// Null where the application cannot list them, as in a browser.
final galleryProvider = Provider<GallerySource?>(
  (ref) =>
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS) &&
          !const bool.fromEnvironment('FLUTTER_TEST')
      ? _PhoneGallery()
      : null,
);
