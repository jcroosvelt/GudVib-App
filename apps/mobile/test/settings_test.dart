import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/net_client.dart';
import 'package:gudvib/features/calls/data/call_tone.dart';
import 'package:gudvib/features/settings/preferences.dart';
import 'package:gudvib/features/settings/presentation/network_screens.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('the new settings are kept', () {
    final kept = Preferences.fromJson(
      const Preferences(
        toneChats: 2,
        ringtone: 0,
        reminders: true,
        ephemeral: 604800,
        bubbleStyle: 7,
        accent: 3,
        proxy: 'proxy.example:8080',
        saveMedia: false,
      ).toJson(),
    );
    expect(kept.toneChats, 2);
    expect(kept.ringtone, 0);
    expect(kept.reminders, isTrue);
    expect(kept.ephemeral, 604800);
    expect(kept.bubbleStyle, 7);
    expect(kept.accent, 3);
    expect(kept.proxy, 'proxy.example:8080');
    expect(kept.saveMedia, isFalse);
    // On unless it is switched off.
    expect(Preferences.fromJson(const {}).saveMedia, isTrue);
  });

  test('a proxy is an address and a port', () {
    expect(isProxyAddress('192.168.1.10:8080'), isTrue);
    expect(isProxyAddress('proxy.example:3128'), isTrue);
    for (final bad in ['proxy', 'proxy:0', 'a b:80', 'x:70000', 'x:80; y']) {
      expect(isProxyAddress(bad), isFalse, reason: bad);
    }
  });

  test('bytes are counted both ways', () async {
    bytesSent = 0;
    bytesReceived = 0;
    final client = MeteredClient(
      MockClient((request) async => http.Response('x' * 50, 200)),
    );
    await client.post(Uri.parse('https://api.example'), body: 'y' * 20);
    expect(bytesSent, 20);
    expect(bytesReceived, 50);
  });

  test('every sound that can be chosen is in the Android resources', () {
    for (final (prefix, names) in [
      ('ring', ringtoneNames),
      ('tone', messageToneNames),
    ]) {
      for (var i = 1; i <= names.length; i++) {
        final file = File('android/app/src/main/res/raw/${prefix}_$i.ogg');
        expect(file.existsSync(), isTrue, reason: file.path);
      }
    }
  });
}
