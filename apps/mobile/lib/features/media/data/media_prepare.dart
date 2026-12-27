import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import 'media_models.dart';
import 'media_platform.dart';

/// Long side of a photo sent: sharp on a phone, text stays readable.
const photoSide = 2560;
const _quality = 88;
const _thumbSide = 160;

enum MediaProblem { tooLarge, unsupported }

class MediaError implements Exception {
  const MediaError(this.problem);

  final MediaProblem problem;
}

/// Turned the right way, reduced, and stripped of what the camera recorded
/// (place, date, device). Null when the picture cannot be read.
MediaDraft? compressPhoto(Uint8List bytes) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Exception {
    return null;
  }
  if (decoded == null) return null;
  var photo = img.bakeOrientation(decoded);
  if (photo.width > photoSide || photo.height > photoSide) {
    photo = photo.width >= photo.height
        ? img.copyResize(
            photo,
            width: photoSide,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            photo,
            height: photoSide,
            interpolation: img.Interpolation.average,
          );
  }
  photo
    ..exif = img.ExifData()
    ..iccProfile = null
    ..textData = null;
  final thumb = photo.width >= photo.height
      ? img.copyResize(photo, width: _thumbSide)
      : img.copyResize(photo, height: _thumbSide);
  return MediaDraft(
    bytes: img.encodeJpg(photo, quality: _quality),
    mime: 'image/jpeg',
    width: photo.width,
    height: photo.height,
    thumb: img.encodeJpg(thumb, quality: 55),
  );
}

Future<MediaDraft> preparePhoto(XFile file) async {
  if (await file.length() > maxMediaBytes) {
    throw const MediaError(MediaProblem.tooLarge);
  }
  final draft = await compute(compressPhoto, await file.readAsBytes());
  if (draft == null) throw const MediaError(MediaProblem.unsupported);
  return draft;
}

/// Largest video taken in before compression.
const maxVideoInput = 1024 * 1024 * 1024;

/// A phone sends a 1080p copy; a browser sends the video as it is.
Future<MediaDraft> prepareVideo(
  XFile file, {
  void Function(double)? onProgress,
}) async {
  if (await file.length() > maxVideoInput) {
    throw const MediaError(MediaProblem.tooLarge);
  }
  final compressed = await compressVideoFile(file.path, onProgress ?? (_) {});
  final sent = compressed == null ? file : XFile(compressed);
  try {
    if (await sent.length() > maxMediaBytes) {
      throw const MediaError(MediaProblem.tooLarge);
    }
    final name = file.name.toLowerCase();
    final mime = compressed != null
        ? 'video/mp4'
        : videoTypes.contains(file.mimeType)
        ? file.mimeType!
        : name.endsWith('.webm')
        ? 'video/webm'
        : name.endsWith('.mov')
        ? 'video/quicktime'
        : 'video/mp4';
    final controller = videoFromPath(sent.path);
    try {
      await controller.initialize();
      final value = controller.value;
      return MediaDraft(
        bytes: await sent.readAsBytes(),
        mime: mime,
        width: value.size.width.round(),
        height: value.size.height.round(),
        // Rounded up: a video a little over the limit is over it.
        seconds: (value.duration.inMilliseconds / 1000).ceil(),
      );
    } on Exception {
      throw const MediaError(MediaProblem.unsupported);
    } finally {
      await controller.dispose();
    }
  } finally {
    if (compressed != null) await deleteCompressed(compressed, file.path);
  }
}
