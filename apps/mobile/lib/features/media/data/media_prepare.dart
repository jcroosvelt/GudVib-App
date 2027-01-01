import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import 'crop.dart';
import 'media_models.dart';
import 'media_platform.dart';
import 'photo_effects.dart';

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
///
/// With [hd], nothing is reduced: a JPEG nobody retouched keeps its very
/// pixels, only what the camera recorded is cut out of the file.
MediaDraft? compressPhoto(
  Uint8List bytes, {
  PhotoEffect effect = PhotoEffect.none,
  int quarterTurns = 0,
  bool hd = false,
  CropArea crop = CropArea.full,
}) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } on Exception {
    return null;
  }
  if (decoded == null) return null;
  var photo = img.bakeOrientation(decoded);
  if (quarterTurns % 4 != 0) {
    photo = img.copyRotate(photo, angle: 90 * (quarterTurns % 4));
  }
  // Framed on the picture as shown, before anything is reduced.
  photo = crop.apply(photo);
  if (!hd && (photo.width > photoSide || photo.height > photoSide)) {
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
  final matrix = effect.matrix;
  if (matrix != null) photo = _colour(photo, matrix);
  photo
    ..exif = img.ExifData()
    ..iccProfile = null
    ..textData = null;
  final thumb = photo.width >= photo.height
      ? img.copyResize(photo, width: _thumbSide)
      : img.copyResize(photo, height: _thumbSide);
  final untouched = hd && matrix == null && quarterTurns % 4 == 0 && crop.isFull
      // Read from the file: decoding has already turned [decoded].
      ? stripJpeg(bytes, img.decodeJpgExif(bytes)?.imageIfd.orientation)
      : null;
  return MediaDraft(
    bytes: untouched ?? img.encodeJpg(photo, quality: hd ? 97 : _quality),
    mime: 'image/jpeg',
    width: photo.width,
    height: photo.height,
    thumb: img.encodeJpg(thumb, quality: 55),
  );
}

img.Image _colour(img.Image source, List<double> m) {
  final photo = source.convert(numChannels: 3);
  for (final pixel in photo) {
    final r = pixel.r, g = pixel.g, b = pixel.b;
    double row(int i) =>
        (m[i] * r + m[i + 1] * g + m[i + 2] * b + m[i + 4]).clamp(0, 255);
    pixel
      ..r = row(0)
      ..g = row(5)
      ..b = row(10);
  }
  return photo;
}

/// The same JPEG without the blocks that describe the shot (Exif with its
/// place, XMP, comments). Only the way to turn it is written back. Null when
/// this is not a JPEG that can be read block by block.
Uint8List? stripJpeg(Uint8List bytes, int? orientation) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
  final out = BytesBuilder()..add(const [0xFF, 0xD8]);
  if (orientation != null && orientation > 1 && orientation <= 8) {
    out.add([
      0xFF, 0xE1, 0x00, 0x22, //
      0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // "Exif"
      0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08,
      0x00, 0x01, // one entry: orientation
      0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01,
      0x00, orientation, 0x00, 0x00,
      0x00, 0x00, 0x00, 0x00,
    ]);
  }
  var at = 2;
  while (at + 4 <= bytes.length) {
    if (bytes[at] != 0xFF) return null;
    final marker = bytes[at + 1];
    if (marker == 0xFF) {
      at++;
      continue;
    }
    final length = (bytes[at + 2] << 8) | bytes[at + 3];
    final end = at + 2 + length;
    if (length < 2 || end > bytes.length) return null;
    // The picture itself starts here. What follows its end (a second picture,
    // a video of the moment) is not sent.
    if (marker == 0xDA) {
      var stop = end;
      while (stop + 1 < bytes.length &&
          !(bytes[stop] == 0xFF && bytes[stop + 1] == 0xD9)) {
        // A later block of a progressive picture has its own length.
        if (bytes[stop] == 0xFF &&
            const [0xC4, 0xDA, 0xDB, 0xDD].contains(bytes[stop + 1]) &&
            stop + 4 <= bytes.length) {
          stop += 2 + ((bytes[stop + 2] << 8) | bytes[stop + 3]);
        } else {
          stop++;
        }
      }
      if (stop + 2 > bytes.length) return null;
      out.add(Uint8List.sublistView(bytes, at, stop + 2));
      return out.takeBytes();
    }
    // Kept: the frame and its tables, JFIF, the colour profile, Adobe.
    final drop =
        marker == 0xFE ||
        (marker >= 0xE1 &&
            marker <= 0xEF &&
            marker != 0xE2 &&
            marker != 0xEE) ||
        // The colour profile block also carries extra pictures.
        (marker == 0xE2 && !_starts(bytes, at + 4, 'ICC_PROFILE'));
    if (!drop) out.add(Uint8List.sublistView(bytes, at, end));
    at = end;
  }
  return null;
}

bool _starts(Uint8List bytes, int at, String text) =>
    at + text.length <= bytes.length &&
    String.fromCharCodes(bytes, at, at + text.length) == text;

typedef PhotoChoice = ({
  Uint8List source,
  PhotoEffect effect,
  int quarterTurns,
  bool hd,
  CropArea crop,
});

MediaDraft? _finish(PhotoChoice choice) => compressPhoto(
  choice.source,
  effect: choice.effect,
  quarterTurns: choice.quarterTurns,
  hd: choice.hd,
  crop: choice.crop,
);

const _photos = MethodChannel('gudvib/photo');

/// On Android, the phone's own decoder: many times faster than doing it here,
/// and without filling the memory. Null where it is not there or cannot.
Future<MediaDraft?> _native(PhotoChoice choice) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  // An untouched picture in full quality keeps its very pixels.
  if (choice.hd &&
      choice.effect.matrix == null &&
      choice.quarterTurns % 4 == 0 &&
      choice.crop.isFull) {
    return null;
  }
  try {
    final made = await _photos.invokeMapMethod<String, Object?>(
      'prepare',
      <String, Object?>{
        'bytes': choice.source,
        'side': choice.hd ? 0 : photoSide,
        'quality': choice.hd ? 97 : _quality,
        'turns': choice.quarterTurns,
        'thumbSide': _thumbSide,
        'crop': [
          choice.crop.left,
          choice.crop.top,
          choice.crop.right,
          choice.crop.bottom,
        ],
        'matrix': ?choice.effect.matrix?.map((v) => v.toDouble()).toList(),
      },
    );
    if (made == null) return null;
    return MediaDraft(
      bytes: made['bytes']! as Uint8List,
      mime: 'image/jpeg',
      width: made['width']! as int,
      height: made['height']! as int,
      thumb: made['thumb']! as Uint8List,
    );
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

/// The photo as chosen on the preview screen.
Future<MediaDraft> finishPhoto(PhotoChoice choice) async {
  final draft = await _native(choice) ?? await compute(_finish, choice);
  if (draft == null) throw const MediaError(MediaProblem.unsupported);
  if (draft.bytes.length > maxMediaBytes) {
    throw const MediaError(MediaProblem.tooLarge);
  }
  return draft;
}

MediaDraft? _reduce(Uint8List bytes) => compressPhoto(bytes);

Future<MediaDraft> preparePhoto(XFile file) async {
  if (await file.length() > maxMediaBytes) {
    throw const MediaError(MediaProblem.tooLarge);
  }
  final source = await file.readAsBytes();
  final draft =
      await _native((
        source: source,
        effect: PhotoEffect.none,
        quarterTurns: 0,
        hd: false,
        crop: CropArea.full,
      )) ??
      await compute(_reduce, source);
  if (draft == null) throw const MediaError(MediaProblem.unsupported);
  return MediaDraft(
    bytes: draft.bytes,
    mime: draft.mime,
    width: draft.width,
    height: draft.height,
    thumb: draft.thumb,
    source: source,
  );
}

/// Largest video taken in before compression.
const maxVideoInput = 1024 * 1024 * 1024;

/// A phone sends a 720p copy, or smaller; a browser sends the video as it is.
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
      final thumb = await videoThumbnail(sent.path, _thumbSide);
      return MediaDraft(
        // Too large a picture would be refused by those who receive it.
        thumb: thumb != null && thumb.length <= 18000 ? thumb : null,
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
