import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import 'chat_models.dart';
import 'recording_io.dart' if (dart.library.js_interop) 'recording_web.dart';

/// Records one voice note at a time, at speech quality.
class VoiceRecorder {
  final _recorder = AudioRecorder();
  final _watch = Stopwatch();
  var _mime = 'audio/mp4';

  /// False if the microphone is refused or missing.
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    // Browsers record Opus; phones record AAC.
    final opus =
        kIsWeb && await _recorder.isEncoderSupported(AudioEncoder.opus);
    _mime = opus ? 'audio/webm' : 'audio/mp4';
    final path = await recordingPath();
    await _recorder.start(
      RecordConfig(
        encoder: opus ? AudioEncoder.opus : AudioEncoder.aacLc,
        bitRate: 24000,
        sampleRate: opus ? 48000 : 22050,
        numChannels: 1,
      ),
      path: path,
    );
    _watch
      ..reset()
      ..start();
    return true;
  }

  int get seconds => _watch.elapsed.inSeconds;

  /// Null if nothing usable was recorded.
  Future<Voice?> stop() async {
    _watch.stop();
    final path = await _recorder.stop();
    if (path == null) return null;
    final bytes = await takeRecording(path);
    if (bytes.isEmpty || bytes.length > maxVoiceBytes) return null;
    final length = _watch.elapsed.inSeconds.clamp(1, maxVoiceSeconds);
    return Voice(bytes, _mime, length);
  }

  Future<void> cancel() async {
    _watch.stop();
    await _recorder.cancel();
  }

  Future<void> dispose() => _recorder.dispose();
}
