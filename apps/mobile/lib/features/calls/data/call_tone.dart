import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Which side of a ringing call is heard.
enum Tone {
  /// The phone being called: two short rings.
  incoming,

  /// The one calling: a long, soft beep.
  outgoing,
}

const _rate = 8000;

/// One cycle of the tone as a WAV file, made here: nothing to download.
Uint8List toneWave(Tone tone) {
  final (seconds, high, loud, frequencies) = switch (tone) {
    Tone.incoming => (
      3.0,
      const [(0.0, 0.4), (0.6, 1.0)],
      0.45,
      const [440.0, 554.0],
    ),
    Tone.outgoing => (5.0, const [(0.0, 1.5)], 0.18, const [425.0]),
  };
  final count = (seconds * _rate).round();
  final data = ByteData(44 + count * 2);
  void text(int at, String value) {
    for (var i = 0; i < value.length; i++) {
      data.setUint8(at + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + count * 2, Endian.little);
  text(8, 'WAVEfmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, _rate, Endian.little)
    ..setUint32(28, _rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, count * 2, Endian.little);
  for (var i = 0; i < count; i++) {
    final at = i / _rate;
    var value = 0.0;
    for (final (start, end) in high) {
      if (at < start || at >= end) continue;
      // Faded in and out, so that it does not click.
      final fade = min(1.0, min(at - start, end - at) / 0.02);
      for (final frequency in frequencies) {
        value += sin(2 * pi * frequency * at) / frequencies.length;
      }
      value *= fade * loud;
    }
    data.setInt16(44 + i * 2, (value * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

/// Plays a tone in a loop until stopped. A device that cannot (a browser that
/// wants a click first) stays silent: the screen says it all.
class CallTone {
  AudioPlayer? _player;
  var _stopped = false;

  Future<void> play(Tone tone) async {
    try {
      final player = _player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      if (_stopped) return;
      await player.play(BytesSource(toneWave(tone), mimeType: 'audio/wav'));
      if (_stopped) await player.stop();
    } catch (_) {
      // Silent, see above.
    }
  }

  void stop() {
    if (_stopped) return;
    _stopped = true;
    final player = _player;
    player?.stop().catchError((_) {}).whenComplete(player.dispose).ignore();
  }
}
