// Statuses between devices, with the real encryption library.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/keys/device_keys.dart';

import 'support/fake_relay.dart';
import 'support/fakes.dart';

const _library = '../../packages/crypto/target/release/libgudvib_crypto.so';

void main() {
  late CryptoEngine engine;

  setUpAll(() async {
    final path = File(_library).absolute.path;
    engine =
        await loadCryptoEngine(path) ??
        (throw StateError('Build it: infra/build-env/build-crypto.sh host'));
  });

  Future<Messaging> person(
    FakeRelay relay,
    String name, {
    bool receipts = false,
  }) async {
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
      sendsReadReceipts: () async => receipts,
    );
  }

  test(
    'a status reaches contacts, is seen, liked, answered and taken back',
    () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann', receipts: true);
      final ben = await person(relay, 'ben', receipts: true);
      final chat = await ann.open('ben');
      await ann.send(chat, 'salut');
      await ben.sync();

      final published = await ann.publishStatus(
        text: 'secret du jour',
        background: 16,
        chatIds: [chat],
      );
      expect(published.reached, 1);
      expect(relay.everything, isNot(contains('secret du jour')));
      await ben.sync();
      final got = (await ben.statuses()).single;
      expect(
        (got.text, got.background, got.mine, got.seen),
        ('secret du jour', 16, false, false),
      );
      // A status is not a message of the conversation.
      expect((await ben.conversations()).single.messages, hasLength(1));
      expect((await ben.conversations()).single.unread, 1);

      await ben.seeStatus(got);
      await ann.sync();
      expect((await ann.statuses()).single.viewers.values, [false]);
      await ben.seeStatus((await ben.statuses()).single, liked: true);
      await ann.sync();
      expect((await ann.statuses()).single.viewers.values, [true]);

      final theirs = (await ben.conversations()).single.id;
      await ben.send(theirs, 'joli', about: got);
      await ann.sync();
      final reply = (await ann.conversations()).single.messages.last;
      expect((reply.text, reply.statusQuote), ('joli', 'secret du jour'));

      await ann.deleteStatus(published.post.id);
      await ben.sync();
      expect(await ann.statuses(), isEmpty);
      expect(await ben.statuses(), isEmpty);
    },
  );

  test('sharing a status again tells its author alone', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'salut');
    await ben.sync();
    await ann.publishStatus(text: 'à répéter', chatIds: [chat]);
    await ben.sync();

    await ben.tellShared((await ben.statuses()).single);
    expect(relay.shared, ['ann']);
    await ann.sync();
    final mine = (await ann.statuses()).single;
    expect(mine.sharedBy, hasLength(1));
    // Not a message, and not a view.
    expect((await ann.conversations()).single.messages, hasLength(1));
  });

  test('without read receipts a view stays private, a like does not', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'salut');
    await ann.publishStatus(text: 'discret', chatIds: [chat]);
    await ben.sync();
    await ben.seeStatus((await ben.statuses()).single);
    await ann.sync();
    expect((await ann.statuses()).single.viewers, isEmpty);
    await ben.seeStatus((await ben.statuses()).single, liked: true);
    await ann.sync();
    expect((await ann.statuses()).single.viewers.values, [true]);
  });

  test('voice and group statuses travel; old ones are refused', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final group = await ann.createGroup('Plage', ['ben']);
    await ben.sync();
    await ann.publishStatus(
      voice: const Voice([1, 2, 3, 4], 'audio/webm', 9),
      group: group,
    );
    await ben.sync();
    final got = (await ben.statuses()).single;
    expect((got.group, got.voiceSeconds), (group, 9));
    expect((await ben.statusVoice(got))!.bytes, [1, 2, 3, 4]);
    expect(
      () => ann.publishStatus(
        voice: const Voice([1], 'audio/webm', 61),
        group: group,
      ),
      throwsA(anything),
    );
  });

  test('written without network, a status leaves when it returns', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    relay.down.add('ann');
    final result = await ann.publishStatus(
      text: 'sans réseau',
      chatIds: [chat],
    );
    expect(result.post.waiting, isTrue);
    expect((await ann.statuses()).single.waiting, isTrue);
    expect(await ann.hasWaiting(), isTrue);
    await ann.flush();
    expect((await ann.statuses()).single.waiting, isTrue);
    relay.down.clear();
    await ann.flush();
    expect(await ann.hasWaiting(), isFalse);
    await ann.flush();
    await ben.sync();
    expect((await ben.statuses()).single.text, 'sans réseau');
  });
}
