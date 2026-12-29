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

typedef _Sound = ({
  double seconds,
  List<(double, double, List<double>)> notes,
  double loud,
});

/// The ringtones one can choose, after silence.
const ringtones = 3;
const _ringtones = <_Sound>[
  // Two short rings.
  (
    seconds: 3.0,
    notes: [
      (0.0, 0.4, [440.0, 554.0]),
      (0.6, 1.0, [440.0, 554.0]),
    ],
    loud: 0.45,
  ),
  // Rising chime.
  (
    seconds: 2.6,
    notes: [
      (0.0, 0.25, [523.0]),
      (0.25, 0.5, [659.0]),
      (0.5, 0.75, [784.0]),
      (0.75, 1.3, [1046.0]),
    ],
    loud: 0.4,
  ),
  // Soft pulse.
  (
    seconds: 2.4,
    notes: [
      (0.0, 0.18, [660.0]),
      (0.28, 0.46, [660.0]),
      (0.56, 0.74, [660.0]),
      (0.9, 1.4, [495.0]),
    ],
    loud: 0.35,
  ),
];

/// The message sounds one can choose, after silence.
const messageTones = 3;
const _messageTones = <_Sound>[
  (
    seconds: 0.45,
    notes: [
      (0.0, 0.1, [740.0]),
      (0.1, 0.35, [988.0]),
    ],
    loud: 0.35,
  ),
  (
    seconds: 0.7,
    notes: [
      (0.0, 0.6, [1046.0, 1318.0]),
    ],
    loud: 0.3,
  ),
  (
    seconds: 0.35,
    notes: [
      (0.0, 0.08, [1200.0]),
      (0.08, 0.2, [600.0]),
    ],
    loud: 0.35,
  ),
];

/// The sound as a WAV file, made here: nothing to download.
Uint8List _wave(_Sound sound) {
  final count = (sound.seconds * _rate).round();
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
    for (final (start, end, frequencies) in sound.notes) {
      if (at < start || at >= end) continue;
      // Faded in and out, so that it does not click.
      final fade = min(1.0, min(at - start, end - at) / 0.02);
      for (final frequency in frequencies) {
        value += sin(2 * pi * frequency * at) / frequencies.length;
      }
      value *= fade * sound.loud;
    }
    data.setInt16(44 + i * 2, (value * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

/// One cycle of a call's tone; [ringtone] picks among [ringtones].
Uint8List toneWave(Tone tone, {int ringtone = 1}) => _wave(
  tone == Tone.incoming
      ? _ringtones[(ringtone - 1).clamp(0, ringtones - 1)]
      : (
          seconds: 5.0,
          notes: const [
            (0.0, 1.5, [425.0]),
          ],
          loud: 0.18,
        ),
);

/// Plays the sound of a new message once; 0 is silent.
Future<void> playMessageTone(int tone) async {
  if (tone < 1 || tone > messageTones) return;
  try {
    final player = AudioPlayer();
    player.onPlayerComplete.first.then((_) => player.dispose()).ignore();
    await player.play(
      BytesSource(_wave(_messageTones[tone - 1]), mimeType: 'audio/wav'),
    );
  } catch (_) {
    // A device that cannot stays silent: the banner is there.
  }
}

/// Plays a ringtone once, to choose it.
Future<void> previewRingtone(int ringtone) async {
  if (ringtone < 1 || ringtone > ringtones) return;
  try {
    final player = AudioPlayer();
    player.onPlayerComplete.first.then((_) => player.dispose()).ignore();
    await player.play(
      BytesSource(
        toneWave(Tone.incoming, ringtone: ringtone),
        mimeType: 'audio/wav',
      ),
    );
  } catch (_) {
    // As above.
  }
}

/// Plays a tone in a loop until stopped. A device that cannot (a browser that
/// wants a click first) stays silent: the screen says it all.
class CallTone {
  AudioPlayer? _player;
  var _stopped = false;

  Future<void> play(Tone tone, {int ringtone = 1}) async {
    if (tone == Tone.incoming && ringtone == 0) return;
    try {
      final player = _player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      if (_stopped) return;
      await player.play(
        BytesSource(toneWave(tone, ringtone: ringtone), mimeType: 'audio/wav'),
      );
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
