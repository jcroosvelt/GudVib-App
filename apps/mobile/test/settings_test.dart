import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:gudvib/features/settings/data/media_rules.dart';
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
        repeatMinutes: 5,
        ephemeral: 604800,
        bubbleStyle: 7,
        accent: 3,
        proxy: 'proxy.example:8080',
        autoWifi: MediaRules(videos: true, maxMb: 50),
        saveGroups: MediaRules(on: false),
        streamVideos: false,
        callSaver: CallSaver.always,
      ).toJson(),
    );
    expect(kept.toneChats, 2);
    expect(kept.ringtone, 0);
    expect(kept.repeatMinutes, 5);
    expect(kept.ephemeral, 604800);
    expect(kept.bubbleStyle, 7);
    expect(kept.accent, 3);
    expect(kept.proxy, 'proxy.example:8080');
    expect(kept.autoWifi.videos, isTrue);
    expect(kept.autoWifi.maxMb, 50);
    expect(kept.saveGroups.on, isFalse);
    expect(kept.saveChats.on, isTrue);
    expect(kept.streamVideos, isFalse);
    expect(kept.callSaver, CallSaver.always);
    // The single switch of earlier versions turns all three off.
    final old = Preferences.fromJson(const {'galleryMedia': false});
    expect(old.saveChats.on || old.saveGroups.on || old.saveChannels.on, false);
    expect(Preferences.fromJson(const {}).saveChats.on, isTrue);
  });

  test('what is downloaded without asking follows the network', () {
    MediaRef file({int? seconds, String? name, int size = 2 * 1024 * 1024}) =>
        MediaRef(
          id: 'f',
          key: '',
          mime: 'x/y',
          size: size,
          width: 1,
          height: 1,
          seconds: seconds,
          name: name,
        );
    const prefs = Preferences();
    bool mobile(MediaRef ref) =>
        prefs.downloadsOn(NetworkKind.mobile)!.allows(ref);
    bool wifi(MediaRef ref) => prefs.downloadsOn(NetworkKind.wifi)!.allows(ref);
    expect(mobile(file()), isTrue);
    expect(mobile(file(seconds: 3)), isFalse);
    expect(mobile(file(name: 'a.pdf')), isFalse);
    expect(wifi(file(seconds: 3)), isTrue);
    expect(wifi(file(seconds: 3, size: 20 * 1024 * 1024)), isFalse);
    expect(prefs.downloadsOn(NetworkKind.none), isNull);
    expect(CallSaver.roaming.applies(NetworkKind.roaming), isTrue);
    expect(CallSaver.roaming.applies(NetworkKind.mobile), isFalse);
    expect(CallSaver.mobile.applies(NetworkKind.wifi), isFalse);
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
