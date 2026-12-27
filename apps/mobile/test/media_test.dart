// Photos and videos: the encryption of files, then between devices.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/calls/data/calls_repository.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/keys/device_keys.dart';
import 'package:gudvib/features/media/data/media_cipher.dart';
import 'package:gudvib/features/media/data/media_models.dart';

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
