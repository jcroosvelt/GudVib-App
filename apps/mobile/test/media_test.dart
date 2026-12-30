import 'dart:convert';
// Photos and videos: the encryption of files, then between devices.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/calls/data/calls_repository.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/keys/device_keys.dart';
import 'package:gudvib/features/media/data/media_cipher.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:gudvib/features/media/data/media_shelf.dart';
import 'package:gudvib/features/media/data/photo_effects.dart';
import 'package:gudvib/features/media/data/media_prepare.dart';
import 'package:image/image.dart' as img;
import 'package:gudvib/features/media/data/media_stream.dart';

import 'support/fake_relay.dart';
import 'support/fakes.dart';

const _library = '../../packages/crypto/target/release/libgudvib_crypto.so';

/// Three blocks, the last one partial.
final _file = Uint8List.fromList(
  List.generate(2 * mediaBlockBytes + 1000, (i) => (i * 31) % 251),
);

void main() {
  test('a file cannot be altered, shortened or reordered', () async {
    final (:sealed, :key) = await sealMedia(_file);
    expect(sealed.length, sealedSize(_file.length));
    expect(await openMedia(sealed, key, _file.length), _file);

    final altered = Uint8List.fromList(sealed)..[5] ^= 1;
    expect(await openMedia(altered, key, _file.length), isNull);
    const block = mediaBlockBytes + 16;
    final cut = Uint8List.sublistView(sealed, 0, 2 * block);
    expect(await openMedia(cut, key, 2 * mediaBlockBytes), isNull);
    final swapped = Uint8List.fromList([
      ...sealed.sublist(block, 2 * block),
      ...sealed.sublist(0, block),
      ...sealed.sublist(2 * block),
    ]);
    expect(await openMedia(swapped, key, _file.length), isNull);
  });

  group('between devices', () {
    late CryptoEngine engine;

    setUpAll(() async {
      final path = File(_library).absolute.path;
      engine =
          await loadCryptoEngine(path) ??
          (throw StateError('Build it: infra/build-env/build-crypto.sh host'));
    });

    Future<Messaging> person(FakeRelay relay, String name) async {
      final store = MemoryStore();
      final session = RemoteAuthRepository(
        api: ApiClient(relay.client(name), Uri.parse('https://api.example')),
        google: FakeGoogle(),
        store: store,
        platform: 'android',
      );
      await session.signInWithGoogle();
      final keys = DeviceKeys(session: session, engine: engine, store: store);
      final mls = await keys.ensurePublished();
      return Messaging(
        session: session,
        mls: mls!,
        store: store,
        blobs: SealedBlobs(MemoryBlobs(), store),
      );
    }

    final photo = MediaDraft(
      bytes: _file,
      mime: 'image/jpeg',
      width: 800,
      height: 600,
    );

    test('a photo reaches the other person, and only as ciphertext', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      await ann.sendMedia(chat, photo, caption: 'la plage');
      final stored = relay.files.values.single;
      expect(stored.length, sealedSize(_file.length));
      expect(stored.sublist(0, 64), isNot(_file.sublist(0, 64)));
      expect(relay.everything, isNot(contains('la plage')));

      await ben.sync();
      final message = (await ben.conversations()).single.messages.single;
      expect(message.text, 'la plage');
      expect(await ben.mediaBytes(message.media!), _file);
      // Kept on the device: still there once the server has erased it.
      relay.files.clear();
      expect(await ben.mediaBytes(message.media!), _file);
      expect((await ben.sizes()).values.single.media, stored.length);
      await ben.removeMedia(message.id);
    });

    test('a file received is brought in at once, and said so', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      await ann.sendMedia(chat, photo);
      await ben.sync();
      expect(await ben.fetchFiles(), isTrue);
      expect(relay.received.values.single, {'ben'});
      // Nothing left to bring, and the file no longer needs the server.
      expect(await ben.fetchFiles(), isFalse);
      relay.files.clear();
      final message = (await ben.conversations()).single.messages.single;
      expect(message.toFetch, isFalse);
      expect(await ben.mediaBytes(message.media!), _file);
    });

    test('a file waits when the choices say so, until asked for', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      await ann.sendMedia(chat, photo);
      await ben.sync();
      ben.mayFetch = (_) async => false;
      expect(await ben.fetchFiles(), isFalse);
      var message = (await ben.conversations()).single.messages.single;
      expect(message.toFetch, isTrue);
      expect(await ben.hasFile(message.media!), isFalse);
      // Touched: downloaded, and no longer waited for.
      expect(await ben.mediaBytes(message.media!), _file);
      expect(await ben.fetchFiles(), isTrue);
      message = (await ben.conversations()).single.messages.single;
      expect(message.toFetch, isFalse);
    });

    test('files are filed by kind, one copy, and taken back', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final phone = await Directory.systemTemp.createTemp('phone');
      final state = await Directory.systemTemp.createTemp('state');
      addTearDown(() => phone.delete(recursive: true));
      addTearDown(() => state.delete(recursive: true));
      ben
        ..shelf = MediaShelf(
          state: () async => state,
          roots: () async => [phone.path],
        )
        ..inGallery = (group, ref) async => true;
      List<String> filed() => [
        for (final entry in phone.listSync(recursive: true))
          if (entry is File) entry.path.split('GudVib/Media/').last,
      ];

      final chat = await ann.open('ben');
      await ann.sendMedia(chat, photo);
      await ann.sendVoice(chat, const Voice([1, 2, 3], 'audio/mp4', 2));
      await ben.sync();
      expect(await ben.fetchFiles(), isTrue);
      expect(
        filed(),
        unorderedMatches([
          matches(r'^GudVib Photos/IMG-\d{8}-\d{6}\.jpg$'),
          matches(r'^GudVib Messages vocaux/VOC-\d{8}-\d{6}\.m4a$'),
          'GudVib Messages vocaux/.nomedia',
        ]),
      );
      final messages = (await ben.conversations()).single.messages;
      final picture = messages.firstWhere((m) => m.media != null);
      final spoken = messages.firstWhere((m) => m.voiceSeconds != null);
      // Read from the folders: the server has nothing left.
      relay.files.clear();
      expect(await ben.mediaBytes(picture.media!), _file);
      expect((await ben.voice(spoken))!.bytes, [1, 2, 3]);
      expect((await ben.sizes()).values.single.media, _file.length);

      // Taken back by its author: gone from the folder too.
      await ann.deleteForAll(
        chat,
        (await ann.conversations()).single.messages
            .firstWhere((m) => m.media != null)
            .id,
      );
      await ben.sync();
      expect(filed().where((path) => path.endsWith('.jpg')), isEmpty);
    });

    test('what disappears never leaves the application', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final phone = await Directory.systemTemp.createTemp('phone');
      final state = await Directory.systemTemp.createTemp('state');
      addTearDown(() => phone.delete(recursive: true));
      addTearDown(() => state.delete(recursive: true));
      ben.shelf = MediaShelf(
        state: () async => state,
        roots: () async => [phone.path],
      );
      final chat = await ann.open('ben');
      await ann.setTimer(chat, 86400);
      await ann.sendMedia(chat, photo);
      await ben.sync();
      expect(await ben.fetchFiles(), isTrue);
      expect(phone.listSync(recursive: true), isEmpty);
    });

    test('a photo status is shared, and taken back for everyone', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      await ann.send(chat, 'salut');
      await ben.sync();

      final published = await ann.publishStatus(
        media: photo,
        text: 'au soleil',
        downloadable: true,
        chatIds: [chat],
      );
      await ben.sync();
      final got = (await ben.statuses()).single;
      expect((got.text, got.downloadable), ('au soleil', true));
      expect(await ben.mediaBytes(got.media!), _file);

      await ann.deleteStatus(published.post.id);
      expect(relay.files, isEmpty);
      await ben.sync();
      expect(await ben.statuses(), isEmpty);
    });

    test('only what there is to read is announced to closed phones', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      relay.announced.clear();

      await ann.send(chat, 'salut');
      expect(relay.announced, [true]);
      await ben.sync();
      final id = (await ben.conversations()).single.messages.single.id;

      relay.announced.clear();
      await ben.react(chat, id, '👍');
      await ann.sendCall(
        chat,
        '0b9d6a52-1111-4222-8333-944455556666',
        newCallKey(),
        video: false,
      );
      // A call is rung by the server itself.
      expect(relay.announced, [false, false]);
    });

    test('a call rings once, with a key the server never sees', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      const id = '0b9d6a52-1111-4222-8333-944455556666';
      final key = newCallKey();
      await ann.sendCall(chat, id, key, video: true);
      expect(relay.everything, isNot(contains(key)));
      // The caller's own device does not ring.
      expect(ann.takeRinging(), isEmpty);

      await ben.sync();
      expect(ben.takeRinging(), [
        (chatId: chat, id: id, key: key, video: true),
      ]);
      expect(ben.takeRinging(), isEmpty);
      final trace = (await ben.conversations()).single.messages.single;
      expect((trace.call, trace.canEdit), ('video', false));
    });

    test('a file keeps every byte and its name, and only its name', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      final draft = MediaDraft.file(_file, '../../etc/Rapport\u202e.pdf');
      expect((draft.name, draft.mime), ('Rapport.pdf', 'application/pdf'));
      await ann.sendMedia(chat, draft);
      expect(relay.everything, isNot(contains('Rapport')));

      await ben.sync();
      final message = (await ben.conversations()).single.messages.single;
      expect(message.text, '📄 Rapport.pdf');
      expect(message.media!.file, isTrue);
      expect(await ben.mediaBytes(message.media!), _file);
    });

    test('a video is read in pieces while it downloads', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      await ann.sendMedia(chat, photo);
      await ben.sync();
      final ref = (await ben.conversations()).single.messages.single.media!;

      final source = (await ben.mediaSource(ref))!;
      final asked = <int>[];
      final server = await MediaStreamServer.start((
        key: source.key,
        size: source.size,
        mime: source.mime,
        fetch: (start, end) {
          asked.add(start ~/ (mediaBlockBytes + mediaTagBytes));
          return source.fetch(start, end);
        },
        keep: source.keep,
      ));
      addTearDown(server.close);

      Future<(int, Uint8List)> read(Uri url, [String? range]) async {
        final client = HttpClient();
        final request = await client.getUrl(url);
        if (range != null) request.headers.set('range', range);
        final response = await request.close();
        final bytes = <int>[];
        await response.forEach(bytes.addAll);
        client.close();
        return (response.statusCode, Uint8List.fromList(bytes));
      }

      // The end first, as a player looking for the index of the video does.
      final tail = await read(server.url, 'bytes=-500');
      expect(tail.$1, 206);
      expect(tail.$2, _file.sublist(_file.length - 500));
      expect(asked, [2]);

      // Across two blocks, then everything.
      final from = mediaBlockBytes - 10;
      final middle = await read(server.url, 'bytes=$from-${from + 19}');
      expect(middle.$2, _file.sublist(from, from + 20));
      expect((await read(server.url)).$2, _file);
      // Each block came once.
      expect(asked..sort(), [0, 1, 2]);

      // Another address of this port gets nothing.
      expect((await read(server.url.replace(path: '/x'))).$1, 404);
      // Kept once whole: no longer read from the server.
      await pumpEventQueue();
      relay.files.clear();
      expect(await ben.mediaBytes(ref), _file);
      expect(await ben.mediaSource(ref), isNull);
    });

    test('an altered block is not played', () async {
      final (:sealed, :key) = await sealMedia(_file);
      sealed[mediaBlockBytes + 100] ^= 1;
      final server = await MediaStreamServer.start((
        key: key,
        size: _file.length,
        mime: 'video/mp4',
        fetch: (start, end) async => sealed.sublist(start, end),
        keep: (_) async => fail('nothing to keep'),
      ));
      addTearDown(server.close);
      final client = HttpClient();
      final response = await (await client.getUrl(server.url)).close();
      var got = 0;
      await expectLater(
        response.forEach((part) => got += part.length),
        throwsA(anything),
      );
      expect(got, lessThanOrEqualTo(mediaBlockBytes));
      client.close(force: true);
    });

    test('HD keeps the very pixels and drops what the camera wrote', () async {
      final picture = img.Image(width: 3000, height: 2000);
      img.fill(picture, color: img.ColorRgb8(200, 40, 40));
      picture.exif.imageIfd.orientation = 6;
      picture.exif.imageIfd.make = 'SecretCamera';
      final jpg = img.encodeJpg(picture, quality: 100);
      // A second picture appended, as some cameras do.
      final source = Uint8List.fromList([...jpg, ...utf8.encode('TRAILER')]);

      final reduced = compressPhoto(source)!;
      expect((reduced.width, reduced.height), (1707, 2560));

      final hd = compressPhoto(source, hd: true)!;
      expect((hd.width, hd.height), (2000, 3000));
      final text = String.fromCharCodes(hd.bytes);
      expect(text, isNot(contains('SecretCamera')));
      expect(text, isNot(contains('TRAILER')));
      expect(img.decodeJpgExif(hd.bytes)!.imageIfd.orientation, 6);
      // Not encoded again: the compressed picture is byte for byte the same.
      int scan(Uint8List b) =>
          Iterable<int>.generate(b.length - 1)
              .firstWhere((i) => b[i] == 0xFF && b[i + 1] == 0xDA);
      expect(hd.bytes.sublist(scan(hd.bytes)), jpg.sublist(scan(jpg)));
    });

    test('an effect and a turn change the picture that is sent', () {
      final picture = img.Image(width: 40, height: 20);
      img.fill(picture, color: img.ColorRgb8(200, 40, 40));
      final sent = compressPhoto(
        img.encodeJpg(picture),
        effect: PhotoEffect.mono,
        quarterTurns: 1,
      )!;
      expect((sent.width, sent.height), (20, 40));
      final pixel = img.decodeJpg(sent.bytes)!.getPixel(5, 5);
      expect((pixel.r - pixel.b).abs(), lessThan(4));
    });

    test('a video over five minutes is refused as a status', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      expect(
        ann.publishStatus(
          media: MediaDraft(
            bytes: _file,
            mime: 'video/mp4',
            width: 10,
            height: 10,
            seconds: maxStatusVideoSeconds + 1,
          ),
        ),
        throwsA(anything),
      );
      expect(relay.files, isEmpty);
    });
  });
}
