import 'dart:js_interop';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

import 'media_platform.dart';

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
