// What differs between a phone and a browser: playing and saving a file.
import 'package:video_player/video_player.dart';

export 'media_platform_io.dart'
    if (dart.library.js_interop) 'media_platform_web.dart';

class Playback {
  const Playback(this.controller, this.dispose);

  final VideoPlayerController controller;
  final Future<void> Function() dispose;
}
