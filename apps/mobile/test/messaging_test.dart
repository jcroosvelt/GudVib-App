// Two people talking through a relay that keeps the server's rules, with the
// real encryption library.
import 'dart:convert';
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

  test('two people exchange messages the server cannot read', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');

    final chat = await ann.open('ben');
    expect(await ann.safetyNumber(chat), isNull);
    await ann.send(chat, 'Rendez-vous à midi');
    expect(await ben.sync(), isTrue);
    var theirs = (await ben.conversations()).single;
    expect(theirs.displayName, 'ann');
    expect(theirs.unread, 1);
    expect(theirs.messages.single.text, 'Rendez-vous à midi');
    expect(theirs.messages.single.mine, isFalse);

    await ben.send(chat, 'Entendu 👍');
    await ann.sync();
    final ours = (await ann.conversations()).single;
    expect(ours.messages.map((m) => m.text), [
      'Rendez-vous à midi',
      'Entendu 👍',
    ]);
    expect(await ann.safetyNumber(chat), await ben.safetyNumber(chat));
    // A phrase with spaces cannot appear by chance in base64.
    expect(relay.everything, isNot(contains('vous à')));
    expect(
      relay.everything,
      isNot(contains(base64.encode(utf8.encode('Rendez-vous')))),
    );
    // Delivered envelopes are gone.
    expect(relay.waiting, 0);
    await ben.markRead(chat);
    theirs = (await ben.conversations()).single;
    expect(theirs.unread, 0);
  });

  test('a new device is added, and a revoked one is removed', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final phone = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'un');
    await phone.sync();

    final tablet = await person(relay, 'ben');
    await ann.send(chat, 'deux');
    await tablet.sync();
    await phone.sync();
    expect((await tablet.conversations()).single.messages.single.text, 'deux');
    expect((await phone.conversations()).single.messages.last.text, 'deux');

    relay.revoke(phone.mls.identity);
    await ann.send(chat, 'trois');
    await tablet.sync();
    expect((await tablet.conversations()).single.messages.last.text, 'trois');
    expect(relay.recipientsOfLast, [tablet.mls.identity]);
  });

  test('both writing first still ends in one conversation', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ben.open('ann');
    await ann.send(chat, 'moi');
    // Ben has not looked yet when he writes.
    await ben.send(chat, 'moi aussi');
    await ann.sync();
    expect((await ann.conversations()).single.messages.map((m) => m.text), [
      'moi',
      'moi aussi',
    ]);
  });

  test('replies, the timer and local choices', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'question ?');
    await ben.sync();
    final question = (await ben.conversations()).single.messages.single;

    await ben.setTimer(chat, 86400);
    await ben.send(chat, 'réponse', replyTo: question.id);
    await ann.sync();
    var mine = (await ann.conversations()).single;
    // The other side follows the timer, and the reply points at my message.
    expect(mine.timer, 86400);
    expect(mine.message(mine.messages.last.replyTo)?.text, 'question ?');
    expect(mine.messages.last.expiresAt, isNotNull);
    expect(mine.messages.first.expiresAt, isNull);

    await ann.edit(chat, (c) => c.messages.first.starred = true);
    mine = (await ann.conversations()).single;
    expect(mine.messages.first.starred, isTrue);
    expect((await ann.sizes())[chat], greaterThan(0));
    expect((await ben.conversations()).single.messages.first.starred, isFalse);
  });

  test('a voice note arrives whole and leaves with its message', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    final sound = List.generate(200000, (i) => i % 251);
    await ann.sendVoice(chat, Voice(sound, 'audio/webm', 65));
    await ben.sync();
    final message = (await ben.conversations()).single.messages.single;
    expect((message.text, message.voiceSeconds), ('🎤 1:05', 65));
    expect((await ben.voice(message))!.bytes, sound);

    await ben.edit(chat, (c) => c.messages.clear());
    expect(await ben.voice(message), isNull);
  });

  test('a long voice note travels in parts and is one message', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    // Half an hour of speech.
    final sound = List.generate(voicePartBytes * 3 + 1234, (i) => i % 253);
    await ann.sendVoice(chat, Voice(sound, 'audio/mp4', 1800));
    await ben.sync();
    final message = (await ben.conversations()).single.messages.single;
    expect(message.text, '🎤 30:00');
    expect((await ben.voice(message))!.bytes, sound);
    expect((await ann.voice(message))!.bytes, sound);
  });

  test('nobody to receive: the message is not kept as sent', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final chat = await ann.open('carl');
    await expectLater(ann.send(chat, 'allô'), throwsA(isA<ChatFailure>()));
    expect((await ann.conversations()).single.messages, isEmpty);
  });
}
