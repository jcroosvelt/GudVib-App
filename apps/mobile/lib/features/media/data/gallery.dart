// The photos and videos of the phone, shown inside the application.
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart';

/// One photo or video of the phone.
abstract class GalleryItem {
  /// The same picture met in two lists has the same one.
  String get id;

  /// Set for videos only.
  int? get seconds;

  Future<Uint8List?> thumbnail();

  /// The file itself, or a JPEG copy of a photo in a format not read here.
  Future<XFile?> file();

  /// A JPEG copy of a photo, no side longer than [maxSide].
  Future<XFile?> picture(int maxSide, {int quality = 90});
}

/// One folder of pictures, as the phone names it.
class GalleryAlbum {
  const GalleryAlbum({
    required this.id,
    required this.name,
    required this.count,
    this.cover,
  });

  final String id;
  final String name;
  final int count;

  /// Its newest picture.
  final GalleryItem? cover;
}

abstract class GallerySource {
  /// Asks for access; false when refused.
  Future<bool> allow();

  /// The newest first, of the whole phone or of one [album]; an empty page
  /// ends the list.
  Future<List<GalleryItem>> page(
    int page, {
    bool photosOnly = false,
    String? album,
  });

  /// The folders that hold something.
  Future<List<GalleryAlbum>> albums({bool photosOnly = false});

  /// To change a refusal, or which photos were shared.
  Future<void> openSettings();
}

class _Asset implements GalleryItem {
  _Asset(this._asset);

  final AssetEntity _asset;

  @override
  String get id => _asset.id;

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
  /// The lists already asked for, by album; '' is the whole phone.
  final _paths = <String, AssetPathEntity>{};

  @override
  Future<bool> allow() async =>
      (await PhotoManager.requestPermissionExtend()).hasAccess;

  Future<List<AssetPathEntity>> _list({
    required bool photosOnly,
    bool onlyAll = false,
  }) => PhotoManager.getAssetPathList(
    type: photosOnly ? RequestType.image : RequestType.common,
    onlyAll: onlyAll,
    filterOption: FilterOptionGroup(orders: [const OrderOption()]),
  );

  @override
  Future<List<GalleryItem>> page(
    int page, {
    bool photosOnly = false,
    String? album,
  }) async {
    final key = album ?? '';
    if (album == null && (page == 0 || !_paths.containsKey(key))) {
      final all = (await _list(
        photosOnly: photosOnly,
        onlyAll: true,
      )).firstOrNull;
      if (all != null) _paths[key] = all;
    }
    final assets = await _paths[key]?.getAssetListPaged(page: page, size: 90);
    return [for (final asset in assets ?? <AssetEntity>[]) _Asset(asset)];
  }

  @override
  Future<List<GalleryAlbum>> albums({bool photosOnly = false}) async {
    final found = <GalleryAlbum>[];
    for (final path in await _list(photosOnly: photosOnly)) {
      // « All » is the other tab.
      if (path.isAll) continue;
      final count = await path.assetCountAsync;
      if (count == 0) continue;
      final first = await path.getAssetListRange(start: 0, end: 1);
      _paths[path.id] = path;
      found.add(
        GalleryAlbum(
          id: path.id,
          name: path.name,
          count: count,
          cover: first.isEmpty ? null : _Asset(first.first),
        ),
      );
    }
    // The fullest first: the camera and the folders of messengers.
    return found..sort((a, b) => b.count.compareTo(a.count));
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
