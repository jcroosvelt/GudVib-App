import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Which side of a ringing call is heard.
enum Tone {
  /// The phone being called: the chosen ringtone.
  incoming,

  /// The one calling: a long, soft beep.
  outgoing,
}

/// The sounds one can choose, after silence, by their titles. Their files are
/// in the Android resources (`ring_1`…, `tone_1`…), where the notifications
/// find them too.
const ringtoneNames = [
  'Marimbach',
  'Harp',
  'Harmonics',
  'Bliss',
  'Piano',
  'Call me',
];
const messageToneNames = [
  'Xylo',
  'Rhodes',
  'Mallet',
  'Slick',
  'Delay',
  'Positive',
  'Blip',
  'Sintonia',
];

/// Numbers from here on are audio files of the phone: this plus the number the
/// phone gives the file.
const ownSound = 1000;

/// What the phone's player is asked for; null when [tone] is silence or
/// unknown.
String? soundName(String prefix, List<String> names, int tone) {
  if (tone >= ownSound) return 'media:${tone - ownSound}';
  return tone < 1 || tone > names.length ? null : '$prefix$tone';
}

/// The phone's own player, for the sounds of its resources.
const _device = MethodChannel('gudvib/sound');

Future<bool> _tell(String method, [Map<String, Object?>? arguments]) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await _device.invokeMethod<bool>(method, arguments) ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    // In the background, or in a test: nothing to hear.
    return false;
  }
}

/// Plays the sound of a new message once; 0 is silent.
Future<void> playMessageTone(int tone) async {
  final name = soundName('tone_', messageToneNames, tone);
  if (name == null) return;
  await _tell('play', {'name': name, if (tone >= ownSound) 'limit': 8000});
}

/// The little sound of a voice note leaving.
Future<void> playSendSound() async {
  await _tell('play', {'name': 'sent'});
}

/// Plays the start of a ringtone, to choose it.
Future<void> previewRingtone(int ringtone) async {
  final name = soundName('ring_', ringtoneNames, ringtone);
  if (name == null) {
    await _tell('stop');
    return;
  }
  await _tell('play', {'name': name, 'ring': true, 'limit': 6000});
}

/// Gives the notifications received while the application is closed the sounds
/// chosen here: Android keeps a sound with each kind of notification.
/// [own] names the files of the phone that were chosen.
Future<void> useNotificationSounds({
  required int direct,
  required int groups,
  required int ringtone,
  Map<String, String> own = const {},
}) async {
  String title(List<String> names, int tone) => tone >= ownSound
      ? own['$tone'] ?? ''
      : tone < 1 || tone > names.length
      ? ''
      : names[tone - 1];
  await _tell('channels', {
    'messages': {
      for (final tone in {direct, groups})
        '$tone': title(messageToneNames, tone),
    },
    'calls': {'$ringtone': title(ringtoneNames, ringtone)},
  });
}

const _rate = 8000;

/// The beep heard while calling, as a WAV file made here.
Uint8List ringingBackWave() {
  const seconds = 5.0;
  const beep = 1.5;
  const frequency = 425.0;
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
    if (at < beep) {
      // Faded in and out, so that it does not click.
      final fade = min(1.0, min(at, beep - at) / 0.02);
      value = sin(2 * pi * frequency * at) * fade * 0.18;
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
  var _rings = false;

  Future<void> play(Tone tone, {int ringtone = 1}) async {
    if (tone == Tone.incoming) {
      final name = soundName('ring_', ringtoneNames, ringtone);
      if (name == null) return;
      _rings = await _tell('play', {'name': name, 'ring': true, 'loop': true});
      if (!_rings && ringtone >= ownSound) {
        _rings = await _tell('play', {
          'name': 'ring_1',
          'ring': true,
          'loop': true,
        });
      }
      if (_stopped && _rings) await _tell('stop');
      return;
    }
    try {
      final player = _player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      if (_stopped) return;
      await player.play(BytesSource(ringingBackWave(), mimeType: 'audio/wav'));
      if (_stopped) await player.stop();
    } catch (_) {
      // Silent, see above.
    }
  }

  void stop() {
    if (_stopped) return;
    _stopped = true;
    if (_rings) _tell('stop').ignore();
    final player = _player;
    player?.stop().catchError((_) {}).whenComplete(player.dispose).ignore();
  }
}
