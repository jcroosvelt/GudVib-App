import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import 'chat_models.dart';
import 'recording_io.dart' if (dart.library.js_interop) 'recording_web.dart';

/// Records one voice note at a time: mono speech at 16 kbit/s, about 7 MB an
/// hour.
class VoiceRecorder {
  final _recorder = AudioRecorder();
  final _watch = Stopwatch();
  var _mime = 'audio/mp4';

  /// The microphones of the phone, as identifiers and names.
  Future<List<(String, String)>> microphones() async => [
    for (final device in await _recorder.listInputDevices())
      (device.id, device.label),
  ];

  /// False if the microphone is refused or missing. [microphone] is one of
  /// [microphones], or empty for the phone's choice; [pauseMusic] stops what
  /// is playing meanwhile.
  Future<bool> start({bool pauseMusic = true, String microphone = ''}) async {
    if (!await _recorder.hasPermission()) return false;
    // Browsers record Opus; phones record AAC.
    final opus =
        kIsWeb && await _recorder.isEncoderSupported(AudioEncoder.opus);
    _mime = opus ? 'audio/webm' : 'audio/mp4';
    final path = await recordingPath();
    final device = microphone.isEmpty
        ? null
        : (await _recorder.listInputDevices())
              .where((d) => d.id == microphone)
              .firstOrNull;
    await _recorder.start(
      RecordConfig(
        encoder: opus ? AudioEncoder.opus : AudioEncoder.aacLc,
        bitRate: 16000,
        sampleRate: opus ? 48000 : 16000,
        numChannels: 1,
        device: device,
        audioInterruption: pauseMusic
            ? AudioInterruptionMode.pause
            : AudioInterruptionMode.none,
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
    if (bytes.isEmpty) return null;
    final length = max(1, _watch.elapsed.inSeconds);
    return Voice(bytes, _mime, length);
  }

  Future<void> cancel() async {
    _watch.stop();
    await _recorder.cancel();
  }

  Future<void> dispose() => _recorder.dispose();
}
