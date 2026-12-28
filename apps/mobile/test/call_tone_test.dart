import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/calls/data/call_tone.dart';

void main() {
  test('both tones are whole WAV files with sound and silence', () {
    for (final tone in Tone.values) {
      final bytes = toneWave(tone);
      final data = ByteData.sublistView(bytes);
      expect(String.fromCharCodes(bytes, 0, 4), 'RIFF');
      expect(data.getUint32(40, Endian.little), bytes.length - 44);
      final samples = [
        for (var i = 44; i < bytes.length; i += 2)
          data.getInt16(i, Endian.little),
      ];
      expect(samples.any((s) => s.abs() > 3000), isTrue);
      expect(samples.last, 0);
    }
  });
}
