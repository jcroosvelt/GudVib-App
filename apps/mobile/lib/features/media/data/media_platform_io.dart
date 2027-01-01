import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:v_video_compressor/v_video_compressor.dart';
import 'package:video_player/video_player.dart';

import 'media_platform.dart';
import 'media_source.dart';
import 'media_stream.dart';

String _extension(String mime) => switch (mime) {
  'image/jpeg' => 'jpg',
  'video/webm' => 'webm',
  'video/quicktime' => 'mov',
  _ => 'mp4',
};

Future<File> _temporary(Uint8List bytes, String mime) async {
  final folder = await getTemporaryDirectory();
  final name = 'gudvib_${Random.secure().nextInt(1 << 32)}.${_extension(mime)}';
  return File('${folder.path}/$name').writeAsBytes(bytes, flush: true);
}

/// The picked file itself.
VideoPlayerController videoFromPath(String path) =>
    VideoPlayerController.file(File(path));

/// The player needs a file: a clear copy that leaves with the player.
Future<Playback> videoFromBytes(Uint8List bytes, String mime) async {
  final file = await _temporary(bytes, mime);
  final controller = VideoPlayerController.file(file);
  return Playback(controller, () async {
    await controller.dispose();
    if (await file.exists()) await file.delete();
  });
}

/// Plays while the file downloads, on a phone.
Future<Playback?> videoFromSource(MediaSource source) async {
  if (!Platform.isAndroid && !Platform.isIOS) return null;
  final server = await MediaStreamServer.start(source);
  final controller = VideoPlayerController.networkUrl(server.url);
  return Playback(controller, () async {
    await controller.dispose();
    await server.close();
  });
}

/// A 1080p copy without the place or the camera of the original, or null when
/// this device cannot make one. The caller deletes it.
Future<String?> compressVideoFile(
  String path,
  void Function(double) onProgress,
) async {
  if (!Platform.isAndroid && !Platform.isIOS) return null;
  try {
    final result = await VVideoCompressor().compressVideo(
      path,
      const VVideoCompressionConfig.medium(
        includeMetadata: false,
        copyMetadata: false,
      ),
      onProgress: onProgress,
    );
    return result?.compressedFilePath;
  } on Exception {
    return null;
  }
}

/// The first picture of a video, small: what stands for it in the lists.
Future<Uint8List?> videoThumbnail(String path, int side) async {
  if (!Platform.isAndroid && !Platform.isIOS) return null;
  try {
    final made = await VVideoCompressor().getVideoThumbnail(
      path,
      VVideoThumbnailConfig(
        timeMs: 300,
        maxWidth: side,
        maxHeight: side,
        quality: 55,
      ),
    );
    if (made == null) return null;
    final file = File(made.thumbnailPath);
    final bytes = await file.readAsBytes();
    await file.delete();
    return bytes;
  } catch (_) {
    return null;
  }
}

Future<void> deleteCompressed(String path, String original) async {
  final file = File(path);
  if (path != original && await file.exists()) await file.delete();
}

/// A file goes where the person says.
Future<bool> saveFileToDevice(Uint8List bytes, String name, String mime) async {
  try {
    return await FilePicker.saveFile(
          fileName: name,
          bytes: bytes,
          mimeType: mime,
        ) !=
        null;
  } on Exception {
    return false;
  }
}

/// Into the gallery of the phone, in the GudVib album.
Future<bool> saveToDevice(Uint8List bytes, String mime) async {
  if (!await Gal.hasPermission(toAlbum: true) &&
      !await Gal.requestPermission(toAlbum: true)) {
    return false;
  }
  final file = await _temporary(bytes, mime);
  try {
    mime.startsWith('video')
        ? await Gal.putVideo(file.path, album: 'GudVib')
        : await Gal.putImage(file.path, album: 'GudVib');
    return true;
  } on GalException {
    return false;
  } finally {
    await file.delete();
  }
}
