import 'dart:js_interop';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

import 'media_platform.dart';
import 'media_source.dart';

/// A picked file is already a `blob:` address.
VideoPlayerController videoFromPath(String path) =>
    VideoPlayerController.networkUrl(Uri.parse(path));

String _address(Uint8List bytes, String mime) => web.URL.createObjectURL(
  web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime)),
);

Future<Playback> videoFromBytes(Uint8List bytes, String mime) async {
  final url = _address(bytes, mime);
  final controller = VideoPlayerController.networkUrl(Uri.parse(url));
  return Playback(controller, () async {
    await controller.dispose();
    web.URL.revokeObjectURL(url);
  });
}

/// A browser downloads the whole file first.
Future<Playback?> videoFromSource(MediaSource source) async => null;

/// A browser cannot recompress a video.
Future<String?> compressVideoFile(
  String path,
  void Function(double) onProgress,
) async => null;

Future<void> deleteCompressed(String path, String original) async {}

Future<bool> saveFileToDevice(Uint8List bytes, String name, String mime) async {
  final url = _address(bytes, mime);
  web.HTMLAnchorElement()
    ..href = url
    ..download = name
    ..click();
  Future.delayed(
    const Duration(minutes: 1),
    () => web.URL.revokeObjectURL(url),
  );
  return true;
}

/// A download of the browser.
Future<bool> saveToDevice(Uint8List bytes, String mime) async {
  final url = _address(bytes, mime);
  final kind = mime.split('/').last.replaceFirst('quicktime', 'mov');
  web.HTMLAnchorElement()
    ..href = url
    ..download = 'gudvib.${kind.replaceFirst('jpeg', 'jpg')}'
    ..click();
  // The browser reads the address after the click returns.
  Future.delayed(
    const Duration(minutes: 1),
    () => web.URL.revokeObjectURL(url),
  );
  return true;
}

/// A browser shows the sign of a video instead.
Future<Uint8List?> videoThumbnail(String path, int side) async => null;
