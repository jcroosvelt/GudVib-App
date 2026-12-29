import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/calls/data/call_tone.dart';

void main() {
  test('the beep of a call is a whole WAV file with sound and silence', () {
    final bytes = ringingBackWave();
    final data = ByteData.sublistView(bytes);
    expect(String.fromCharCodes(bytes, 0, 4), 'RIFF');
    expect(data.getUint32(40, Endian.little), bytes.length - 44);
    final samples = [
      for (var i = 44; i < bytes.length; i += 2)
        data.getInt16(i, Endian.little),
    ];
    expect(samples.any((s) => s.abs() > 3000), isTrue);
    expect(samples.last, 0);
  });

  testWidgets('the phone is asked for the chosen sounds', (tester) async {
    final asked = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('gudvib/sound'),
      (call) async {
        asked.add(call);
        return true;
      },
    );
    await playMessageTone(0);
    await playMessageTone(2);
    final call = CallTone();
    await call.play(Tone.incoming, ringtone: 6);
    call.stop();
    await useNotificationSounds(direct: 1, groups: 0, ringtone: 4);
    expect(
      [for (final each in asked) (each.method, each.arguments)].toString(),
      [
        ('play', {'name': 'tone_2'}),
        ('play', {'name': 'ring_6', 'ring': true, 'loop': true}),
        ('stop', null),
        (
          'channels',
          {
            'messages': {'1': 'Xylo', '0': ''},
            'calls': {'4': 'Bliss'},
          },
        ),
      ].toString(),
    );
  });
}
