// Polls and task lists: between two devices, the server reading nothing.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/chats/data/capsule.dart';
import 'package:gudvib/features/chats/data/living_card.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/media/data/media_models.dart';
import 'package:gudvib/features/chats/presentation/living_card_view.dart';
import 'package:gudvib/features/keys/device_keys.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_relay.dart';
import 'support/fakes.dart';

const _library = '../../packages/crypto/target/release/libgudvib_crypto.so';

void main() {
  test('one voice each, and only what makes sense', () {
    expect(
      LivingCard.create(tasks: false, title: 'Où ?', items: ['Ici']),
      null,
    );
    expect(
      LivingCard.create(tasks: false, title: 'Où ?', items: ['Ici', 'ici']),
      null,
    );
    final poll = LivingCard.create(
      tasks: false,
      title: 'Où ?',
      items: ['Ici', 'Là', ' '],
    )!;
    Map<String, Object?> vote(List<Object> choices) => {
      'type': 'vote',
      'choices': choices,
    };
    poll.apply('ben', vote([0]));
    poll.apply('ben', vote([1]));
    // Two answers where one is asked, or one that does not exist: ignored.
    poll.apply('ben', vote([0, 1]));
    poll.apply('ben', vote([7]));
    expect(poll.votes, {
      'ben': [1],
    });
    // Only its author and administrators close it.
    poll.apply('ben', {'type': 'close'});
    expect(poll.closed, isFalse);
    poll.apply('ann', {'type': 'close'}, mayClose: true);
    poll.apply('ben', vote([0]));
    expect(poll.countOf(0), 0);
    // What is sent never carries votes, and a received card has none.
    expect(poll.definition().containsKey('votes'), isFalse);
    expect(
      LivingCard.received({...poll.toJson(), 'closed': true})!.votes,
      isEmpty,
    );
    final kept = LivingCard.fromJson(poll.toJson())!;
    expect(kept.countOf(1), 1);
    expect(kept.closed, isTrue);
    expect(kept.history.map((e) => e.what), ['vote', 'vote', 'close']);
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

    test('a poll is answered, ticked and closed on both sides', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      await ann.sendCard(
        chat,
        LivingCard.create(
          tasks: false,
          title: 'Samedi ?',
          items: ['Plage', 'Cinéma'],
        )!,
      );
      await ann.sendCard(
        chat,
        LivingCard.create(tasks: true, title: 'À apporter', items: ['Eau'])!,
      );
      await ben.sync();
      var got = (await ben.conversations()).single.messages;
      expect(got.first.text, '📊 Samedi ?');
      expect(got.first.card!.items, ['Plage', 'Cinéma']);

      await ben.vote(chat, got.first.id, [1]);
      await ben.tick(chat, got.last.id, 0, true);
      await ann.sync();
      var mine = (await ann.conversations()).single.messages;
      expect(mine.first.card!.countOf(1), 1);
      expect(mine.last.card!.done, hasLength(1));
      expect(relay.everything, isNot(contains('Plage')));
      expect(relay.everything, isNot(contains('choices')));

      await ann.closeCard(chat, mine.first.id);
      await ben.sync();
      got = (await ben.conversations()).single.messages;
      expect(got.first.card!.closed, isTrue);
      expect(got.first.card!.votes[myself], [1]);
    });
  });

  group('capsules', () {
    late CryptoEngine engine;

    setUpAll(() async {
      engine = (await loadCryptoEngine(File(_library).absolute.path))!;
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

    test('stays sealed until the date, or is taken back', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      final at = DateTime.now().add(const Duration(days: 2));
      await ann.sendCapsule(chat, at, text: 'joyeux anniversaire');
      await ann.sendCapsule(chat, at, text: 'trop tôt');
      expect(relay.everything, isNot(contains('anniversaire')));
      await ben.sync();
      var got = (await ben.conversations()).single.messages;
      expect(got.first.text, Capsule.label);
      expect(got.first.capsule!.text, isEmpty);
      await ben.openCapsule(chat, got.first.id);
      got = (await ben.conversations()).single.messages;
      expect(got.first.capsule!.opened, isFalse);

      final mine = (await ann.conversations()).single.messages;
      await ann.cancelCapsule(chat, mine.last.id);
      await ben.sync();
      relay.due = true;
      got = (await ben.conversations()).single.messages;
      expect(got.last.capsule!.gone, isTrue);
      await ben.openCapsule(chat, got.first.id);
      got = (await ben.conversations()).single.messages;
      expect(got.first.capsule!.text, 'joyeux anniversaire');
    });

    test('keeps a photo until the date', () async {
      final relay = FakeRelay();
      final ann = await person(relay, 'ann');
      final ben = await person(relay, 'ben');
      final chat = await ann.open('ben');
      final photo = Uint8List.fromList(List.generate(2000, (i) => i % 256));
      await ann.sendCapsule(
        chat,
        DateTime.now().add(const Duration(days: 1)),
        draft: MediaDraft(
          bytes: photo,
          mime: 'image/jpeg',
          width: 10,
          height: 10,
        ),
      );
      await ben.sync();
      var got = (await ben.conversations()).single.messages.single;
      expect(got.media, isNull);
      relay.due = true;
      await ben.openCapsule(chat, got.id);
      got = (await ben.conversations()).single.messages.single;
      expect(await ben.mediaBytes(got.media!), photo);
    });
  });

  testWidgets('a poll is written, then answered from its card', (tester) async {
    LivingCard? written;
    final chosen = <List<int>>[];
    Widget app(Widget home) => MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => written = await CardEditor.open(context),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Samedi ?');
    await tester.enterText(fields.at(1), 'Plage');
    await tester.tap(find.text('Envoyer'));
    await tester.pumpAndSettle();
    expect(written, isNull);
    await tester.enterText(fields.at(2), 'Cinéma');
    await tester.tap(find.text('Envoyer'));
    await tester.pumpAndSettle();
    expect(written!.items, ['Plage', 'Cinéma']);

    await tester.pumpWidget(
      app(
        Scaffold(
          body: LivingCardView(
            written!,
            nameOf: (id) => id,
            onVote: chosen.add,
            onTick: (_, _) {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cinéma'));
    expect(chosen, [
      [1],
    ]);
    expect(find.textContaining('Aucun vote'), findsOneWidget);
    expect(find.text('Clore'), findsNothing);
  });
}
