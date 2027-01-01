// Two people talking through a relay that keeps the server's rules, with the
// real encryption library.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/people/data/device_people.dart';
import 'package:gudvib/features/keys/device_keys.dart';
import 'package:gudvib/features/media/data/media_cipher.dart';
import 'package:gudvib/features/media/data/media_models.dart';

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

  /// Days voice notes are kept, for every device of a test.
  var keepDays = 0;
  setUp(() => keepDays = 0);

  Future<Messaging> person(
    FakeRelay relay,
    String name, {
    bool tellsWhenRead = false,
    bool tellsGroups = true,
    int usualTimer = 0,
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
      sendsReadReceipts: () async => tellsWhenRead,
      sendsGroupReceipts: () => tellsGroups,
      voiceDays: () => keepDays,
      defaultTimer: () => usualTimer,
    );
  }

  test('a shared position arrives, even written without a network', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'me voici');
    await ben.sync();

    relay.down.add('ann');
    expect(await ann.sendPlace(chat, const Place(18.2341, -72.5353)), isTrue);
    relay.down.remove('ann');
    await ann.flush();
    await ben.sync();
    final got = (await ben.conversations()).single.messages.last;
    expect(got.text, placeLabel);
    expect(got.place!.latitude, 18.2341);
    expect(got.place!.longitude, -72.5353);
    expect(got.canEdit, isFalse);

    final sent = (await ann.conversations()).single.messages.last;
    await ann.deleteForAll(chat, sent.id);
    await ben.sync();
    expect((await ben.conversations()).single.messages.last.place, isNull);
  });

  test('a message is kept before it is sent', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    await person(relay, 'ben');
    final chat = await ann.open('ben');
    // So that it is not lost if the application is closed while it leaves.
    Future<bool>? keptFirst;
    ann.onHeld = () => keptFirst = ann.hasWaiting();
    expect(await ann.send(chat, 'salut'), isFalse);
    expect(await keptFirst, isTrue);
    expect(await ann.hasWaiting(), isFalse);
  });

  test('nothing more is sent once someone else takes over', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    await person(relay, 'ben');
    final chat = await ann.open('ben');
    relay.down.add('ann');
    await ann.send(chat, 'plus tard');
    relay.down.remove('ann');
    ann.mustStop = () => true;
    await ann.flush();
    expect(await ann.hasWaiting(), isTrue);
    ann.mustStop = null;
    await ann.flush();
    expect(await ann.hasWaiting(), isFalse);
  });

  test('a message passed on says so, on both sides', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'directement');
    relay.down.add('ann');
    await ann.send(chat, 'repris', forwarded: true);
    relay.down.remove('ann');
    await ann.flush();
    await ben.sync();
    for (final person in [ann, ben]) {
      expect(
        (await person.conversations()).single.messages.map((m) => m.forwarded),
        [false, true],
      );
    }
  });

  test('a large file is sealed and opened beside the screen', () async {
    final clear = Uint8List.fromList(List.generate(3 << 20, (i) => i % 251));
    final (:sealed, :key) = await sealMedia(clear);
    expect(await openMedia(sealed, key, clear.length), clear);
    final blobs = SealedBlobs(MemoryBlobs(), MemoryStore());
    await blobs.put('video', clear);
    expect(await blobs.get('video'), clear);
  });

  test('in a group, people are shown by their handle alone', () {
    const member = GroupMember(
      username: 'jean.paul',
      displayName: 'Jean Paul',
      role: 'member',
    );
    expect(member.displayName, '@jean.paul');
    expect(GroupMember.fromJson(member.toJson()).realName, 'Jean Paul');
    const owner = GroupMember(
      username: '',
      displayName: 'Admin',
      role: 'owner',
    );
    expect(owner.displayName, 'Admin');
  });

  test('a contact renamed here keeps the name I gave', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final chat = await ann.open('ben');
    final own = (await ann.conversations()).single.displayName;
    await ann.rename(chat, '  Benji ');
    // What the server says of them later does not replace it.
    await ann.send(chat, 'salut');
    var shown = (await ann.conversations()).single;
    expect(shown.displayName, 'Benji');
    expect(shown.realName, own);
    await ann.rename(chat, '');
    shown = (await ann.conversations()).single;
    expect(shown.displayName, own);
  });

  test('what is read stays read on a network that answers nothing', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben', tellsWhenRead: true);
    final chat = await ann.open('ben');
    await ann.send(chat, 'salut');
    await ben.sync();
    expect((await ben.conversations()).single.unread, 1);

    final network = relay.stalled['ben'] = Completer<void>();
    // News being asked for holds everything else back.
    final news = ben.sync().then<void>((_) {}, onError: (_) {});
    var seen = false;
    final read = ben.markRead(chat, seen: () => seen = true);
    while (!seen) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect((await ben.conversations()).single.unread, 0);

    // Then the network goes: the author is told once it is back.
    relay.down.add('ben');
    network.complete();
    await news;
    await read;
    expect((await ben.conversations()).single.unread, 0);
    relay.down.remove('ben');
    await ben.flush();
    await ann.sync();
    expect(
      (await ann.conversations()).single.messages.single.status,
      ChatMessage.read,
    );
  });

  test('what is written without a network leaves once it is back', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'avant');
    await ben.sync();

    Future<List<ChatMessage>> mine() async =>
        (await ann.conversations()).single.messages;
    relay.down.add('ann');
    // What was there stays readable.
    expect((await mine()).single.text, 'avant');
    expect(await ann.send(chat, 'un'), isTrue);
    expect(await ann.send(chat, 'à retirer'), isTrue);
    final sound = Voice(List.filled(900, 7), 'audio/webm', 3);
    expect(await ann.sendVoice(chat, sound), isTrue);
    final picture = MediaDraft(
      bytes: Uint8List.fromList(List.generate(4000, (i) => i % 251)),
      mime: 'image/jpeg',
      width: 40,
      height: 40,
    );
    expect(await ann.sendMedia(chat, picture), isTrue);
    var held = await mine();
    expect(held.map((m) => m.waiting), [false, true, true, true, true]);
    expect(await ann.mediaBytes(held.last.media!), picture.bytes);
    // Changed or taken back before it left: nothing to tell anyone.
    await ann.correct(chat, held[1].id, 'un, corrigé');
    await ann.deleteForAll(chat, held[2].id);
    await ann.flush();
    held = await mine();
    expect(held.map((m) => m.waiting), [false, true, true, true]);

    relay.down.remove('ann');
    // Written after: it goes behind those that wait.
    expect(await ann.send(chat, 'dernier'), isTrue);
    await ann.flush();
    held = await mine();
    expect(held.any((m) => m.waiting || m.failed), isFalse);
    await ben.sync();
    final theirs = (await ben.conversations()).single.messages;
    expect(theirs.map((m) => m.text), [
      'avant',
      'un, corrigé',
      sound.label,
      '📷 Photo',
      'dernier',
    ]);
    expect(await ben.voice(theirs[2]), isNotNull);
    expect(await ben.mediaBytes(theirs[3].media!), picture.bytes);
    // Sending again does not double anything.
    await ann.flush();
    await ben.sync();
    expect((await ben.conversations()).single.messages, hasLength(5));
  });

  test('the keys of this device open without the server', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    relay.down.add('ann');
    final keys = DeviceKeys(
      session: ann.session,
      engine: engine,
      store: ann.store,
    );
    expect((await keys.local())?.identity, ann.mls.identity);
  });

  test('voice notes leave the device after the chosen time', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    await person(relay, 'ben');
    final chat = await ann.open('ben');
    final sound = Voice(List.filled(2000, 7), 'audio/webm', 4);
    await ann.sendVoice(chat, sound);
    await ann.sendVoice(chat, sound);
    expect((await ann.sizes())[chat]!.voices, greaterThan(4000));
    // Both are a month and a half old, and one is a favourite.
    await ann.edit(chat, (c) {
      for (var i = 0; i < c.messages.length; i++) {
        final json = c.messages[i].toJson();
        json['sentAt'] = DateTime.now()
            .subtract(const Duration(days: 45))
            .toUtc()
            .toIso8601String();
        c.messages[i] = ChatMessage.fromJson(json)..starred = i == 0;
      }
    });
    keepDays = 90;
    await ann.sync();
    var messages = (await ann.conversations()).single.messages;
    expect(messages.map((m) => m.voiceSeconds), [4, 4]);
    keepDays = 30;
    await ann.sync();
    messages = (await ann.conversations()).single.messages;
    expect(messages.map((m) => m.voiceSeconds), [4, null]);
    expect(await ann.voice(messages.last), isNull);
    expect(await ann.voice(messages.first), isNotNull);
  });

  test('my usual timer applies where nobody chose one', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann', usualTimer: 86400);
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'un');
    await ben.sync();
    var theirs = (await ben.conversations()).single;
    expect(theirs.timer, 86400);
    expect(theirs.messages.single.expiresAt, isNotNull);
    // Turned off by hand: the usual one does not come back.
    await ann.setTimer(chat, 0);
    await ann.send(chat, 'deux');
    await ben.sync();
    theirs = (await ben.conversations()).single;
    expect(theirs.timer, 0);
    expect(theirs.messages.last.expiresAt, isNull);
  });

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
    // Delivered envelopes are gone, once the last receipt is fetched too.
    await ben.sync();
    expect(relay.waiting, 0);
    await ben.markRead(chat);
    theirs = (await ben.conversations()).single;
    expect(theirs.unread, 0);
  });

  test(
    'a new installation writes at once, without waiting for anyone',
    () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      await ann.send(chat, 'un');
      await ben.sync();
      await ben.send(chat, 'deux');
      await ann.sync();

      // Ann installs again: nothing of the conversation is on this phone, and
      // Ben does not write.
      final again = await person(relay, 'ann');
      await again.open('ben');
      await again.send(chat, 'me revoilà');
      await ben.sync();
      expect(
        (await ben.conversations()).single.messages.last.text,
        'me revoilà',
      );
      // And both directions go on.
      await ben.send(chat, 'bienvenue');
      await again.sync();
      expect(
        (await again.conversations()).single.messages.last.text,
        'bienvenue',
      );
      await again.send(chat, 'merci');
      await ben.sync();
      expect((await ben.conversations()).single.messages.last.text, 'merci');
    },
  );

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
    expect(relay.recipientsOfLast, [tablet.mls.identity]);
    await tablet.sync();
    expect((await tablet.conversations()).single.messages.last.text, 'trois');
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
    expect((await ann.sizes())[chat]!.messages, greaterThan(0));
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

  test('a long voice note goes to the file store and is one message', () async {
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
    // Sealed in the store, not inside the message.
    expect(relay.files.values.single.length, greaterThan(sound.length));
    expect(
      relay.files.values.single.sublist(0, 64),
      isNot(sound.sublist(0, 64)),
    );
  });

  test('ticks follow delivery, and reading only if allowed', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben', tellsWhenRead: true);
    final chat = await ann.open('ben');
    Future<int> tick() async =>
        (await ann.conversations()).single.messages.first.status;

    await ann.send(chat, 'vu ?');
    expect(await tick(), ChatMessage.sent);
    await ben.sync();
    await ann.sync();
    expect(await tick(), ChatMessage.delivered);
    await ben.markRead(chat);
    await ann.sync();
    expect(await tick(), ChatMessage.read);

    // Ann does not tell: Ben only learns that it arrived.
    await ben.send(chat, 'oui');
    await ann.sync();
    await ann.markRead(chat);
    await ben.sync();
    expect(
      (await ben.conversations()).single.messages.last.status,
      ChatMessage.delivered,
    );
    // Receipts are not messages.
    expect((await ben.conversations()).single.messages, hasLength(2));
    expect(relay.waiting, 0);
  });

  test('reactions, corrections and deletion for everyone', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final chat = await ann.open('ben');
    await ann.send(chat, 'rendez-vous lundi');
    await ben.sync();
    Future<ChatMessage> at(Messaging who) async =>
        (await who.conversations()).single.messages.first;
    final id = (await at(ben)).id;

    await ben.react(chat, id, '👍');
    await ann.sync();
    expect((await at(ann)).theirReaction, '👍');
    expect((await at(ben)).myReaction, '👍');

    // A pin is seen by both, and can be taken away by either.
    await ben.pin(chat, id, true);
    await ann.sync();
    expect((await at(ann)).pinned, isTrue);
    await ann.pin(chat, id, false);
    await ben.sync();
    expect((await at(ben)).pinned, isFalse);

    await ann.correct(chat, id, 'rendez-vous mardi');
    await ben.sync();
    expect((await at(ben)).text, 'rendez-vous mardi');
    expect((await at(ben)).edited, isTrue);

    // Only the author may correct or delete, whatever the other app sends.
    await ben.correct(chat, id, 'jamais');
    await ben.deleteForAll(chat, id);
    await ann.sync();
    expect((await at(ann)).text, 'rendez-vous mardi');
    expect((await at(ann)).deleted, isFalse);

    await ann.deleteForAll(chat, id);
    await ben.sync();
    for (final who in [ann, ben]) {
      final message = await at(who);
      expect((message.deleted, message.text), (true, ''));
      expect(message.reactions, isEmpty);
    }
  });

  test('a group: its name, its authors, and who is taken out', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final cam = await person(relay, 'cam');
    Future<Conversation> of(Messaging who) async =>
        (await who.conversations()).single;

    final group = await ann.createGroup('Plage samedi', ['ben']);
    await ben.sync();
    expect((await of(ben)).name, 'Plage samedi');
    expect((await of(ben)).messages, isEmpty);
    // The server never saw the name.
    expect(relay.everything, isNot(contains('Plage')));

    await ann.send(group, 'à 9 h ?');
    await ben.sync();
    await ben.send(group, 'oui');
    await ann.addMember(group, 'cam');
    await cam.sync();
    // The newcomer learns the name, not what was said before.
    expect((await of(cam)).name, 'Plage samedi');
    expect((await of(cam)).messages, isEmpty);

    await cam.send(group, 'moi aussi');
    await ben.sync();
    await ann.sync();
    for (final who in [ann, ben]) {
      final chat = await of(who);
      expect(chat.authorOf(chat.messages.last), '@cam');
      expect(chat.members.keys, containsAll(['ann', 'ben', 'cam']));
    }
    expect(await ann.safetyNumber(group), await cam.safetyNumber(group));

    // Nobody corrects or deletes another member's message.
    final first = (await of(cam)).messages.first.id;
    await ben.correct(group, first, 'non');
    final mine = (await of(ann)).messages.last;
    await ben.deleteForAll(group, mine.id);
    await ann.sync();
    await cam.sync();
    expect((await of(cam)).messages.first.text, 'moi aussi');
    expect((await of(ann)).messages.last.deleted, isFalse);
    // Two reactions on one message.
    await ben.react(group, first, '👍');
    await ann.sync();
    await ann.react(group, first, '👍');
    await cam.sync();
    expect((await of(cam)).message(first)!.reactions, '👍 2');

    // Only an administrator renames.
    await ben.editGroup(group, name: 'Pirate');
    await ann.sync();
    expect((await of(ann)).name, 'Plage samedi');
    await ann.editGroup(group, name: 'Plage dimanche');
    await cam.sync();
    expect((await of(cam)).name, 'Plage dimanche');

    await ann.removeMember(group, 'cam');
    // The others learn from the key change who is no longer there.
    await ben.sync();
    final without = await of(ben);
    expect(without.members.keys, isNot(contains('cam')));
    final hers = without.messages.lastWhere((m) => m.from == 'cam');
    expect(without.authorOf(hers), '@cam');
    await cam.sync();
    expect((await of(cam)).left, isTrue);
    final before = (await of(cam)).messages.length;
    await ann.send(group, 'sans cam');
    expect(relay.recipientsOfLast, [ben.mls.identity]);
    await cam.sync();
    expect((await of(cam)).messages, hasLength(before));
    await expectLater(cam.send(group, 'allô ?'), throwsA(isA<ChatFailure>()));
    await ben.sync();
    expect((await of(ben)).messages.last.text, 'sans cam');

    // Added back, the group opens again.
    await ann.addMember(group, 'cam');
    await ann.send(group, 'revoilà');
    await cam.sync();
    expect((await of(cam)).left, isFalse);
    expect((await of(cam)).messages.last.text, 'revoilà');

    await ben.leaveGroup(group);
    expect((await of(ben)).left, isTrue);
    await ann.send(group, 'sans ben');
    expect(relay.recipientsOfLast, [cam.mls.identity]);
    await cam.sync();
    expect((await of(cam)).messages.last.text, 'sans ben');
  });

  test('a group: its picture, ticks, and who may write', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben', tellsWhenRead: true);
    final cam = await person(relay, 'cam', tellsWhenRead: true);
    Future<Conversation> of(Messaging who) async =>
        (await who.conversations()).single;
    late final String group;
    Future<void> settings({required bool send}) async {
      await ann.setGroupSettings(
        group,
        membersCanSend: send,
        membersCanAdd: false,
      );
      await ben.refreshGroup(group);
      await cam.refreshGroup(group);
    }

    group = await ann.createGroup('Plage', [
      'ben',
      'cam',
    ], photo: 'cGhvdG8gZGUgbGEgcGxhZ2U=');
    await ben.sync();
    await cam.sync();
    expect((await of(ben)).photo, 'cGhvdG8gZGUgbGEgcGxhZ2U=');
    expect(relay.everything, isNot(contains('cGhvdG8gZGUgbGEgcGxhZ2U=')));

    // A tick stands for everyone: one member is not enough.
    await ann.send(group, 'on y va ?');
    await ben.sync();
    await ann.sync();
    expect((await of(ann)).messages.last.status, ChatMessage.sent);
    await cam.sync();
    await ann.sync();
    expect((await of(ann)).messages.last.status, ChatMessage.delivered);
    await ben.markRead(group);
    await ann.sync();
    expect((await of(ann)).messages.last.status, ChatMessage.delivered);
    await cam.markRead(group);
    await ann.sync();
    expect((await of(ann)).messages.last.status, ChatMessage.read);

    // Members never change the group; an administrator does.
    await ben.editGroup(group, name: 'Pirate', photo: '', description: 'x');
    await ann.sync();
    expect((await of(ann)).photo, 'cGhvdG8gZGUgbGEgcGxhZ2U=');
    expect((await of(ann)).name, 'Plage');
    expect((await of(ann)).description, isEmpty);
    await ann.editGroup(group, description: 'Sortie du samedi');
    await ben.sync();
    expect((await of(ben)).description, 'Sortie du samedi');
    expect((await of(ben)).name, 'Plage');
    expect(relay.everything, isNot(contains('Sortie du samedi')));

    await settings(send: false);
    await expectLater(ben.send(group, 'moi ?'), throwsA(isA<ChatFailure>()));
    await ann.send(group, 'annonce');
    await ben.sync();
    expect((await of(ben)).messages.last.text, 'annonce');
    // Members still react.
    await ben.react(group, (await of(ben)).messages.last.id, '👍');
    await ann.sync();
    expect((await of(ann)).messages.last.reactions, '👍');
  });

  test('groups can be told less than direct chats', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final ben = await person(
      relay,
      'ben',
      tellsWhenRead: true,
      tellsGroups: false,
    );
    final group = await ann.createGroup('Discret', ['ben']);
    await ann.send(group, 'lu ?');
    await ben.sync();
    await ben.markRead(group);
    await ann.sync();
    final chat = (await ann.conversations()).single;
    expect(chat.messages.last.status, ChatMessage.delivered);
  });

  test('an invitation: nothing is read before it is accepted', () async {
    final relay = FakeRelay()..askFirst.add('cam');
    final ann = await person(relay, 'ann');
    final ben = await person(relay, 'ben');
    final cam = await person(relay, 'cam');

    final group = await ann.createGroup('Surprise', ['ben', 'cam']);
    await ann.send(group, 'avant');
    await cam.sync();
    expect(await cam.conversations(), isEmpty);
    expect((await ann.conversations()).single.invited, ['cam']);

    final invitation = (await cam.invitations()).single;
    expect(invitation.from, 'ann');
    await cam.acceptInvitation(invitation.id);
    // No waiting for a member to let the newcomer in.
    await cam.send(group, 'me voilà');
    await ben.sync();
    await ann.sync();
    for (final member in [ann, ben]) {
      expect(
        (await member.conversations()).single.messages.last.text,
        'me voilà',
      );
    }
    expect((await ann.conversations()).single.invited, isEmpty);
    await cam.sync();
    final joined = (await cam.conversations()).single;
    // The name is said again, and nothing from before can be read.
    expect(joined.name, 'Surprise');
    expect(joined.messages.map((m) => m.text), ['me voilà']);
  });

  test('nobody to receive: the message waits for their return', () async {
    final relay = FakeRelay();
    final ann = await person(relay, 'ann');
    final chat = await ann.open('carl');
    expect(await ann.send(chat, 'allô'), isTrue);
    expect(ann.away, {chat});
    var kept = (await ann.conversations()).single.messages.single;
    expect(kept.waiting, isTrue);
    await ann.flush();
    expect(await ann.hasWaiting(), isTrue);

    final carl = await person(relay, 'carl');
    await ann.flush();
    expect(ann.away, isEmpty);
    kept = (await ann.conversations()).single.messages.single;
    expect(kept.waiting, isFalse);
    await carl.sync();
    expect((await carl.conversations()).single.messages.single.text, 'allô');
  });
}
