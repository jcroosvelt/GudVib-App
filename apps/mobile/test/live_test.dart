// Live broadcasts: the key between devices, and the screens.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/crypto/crypto_engine.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/core/storage/blob_store.dart';
import 'package:gudvib/demo/demo_mode.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/calls/data/calls_repository.dart';
import 'package:gudvib/features/chats/data/messaging.dart';
import 'package:gudvib/features/keys/device_keys.dart';
import 'package:gudvib/features/lives/presentation/live_section.dart';
import 'package:gudvib/features/lives/presentation/live_stage.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_relay.dart';
import 'support/fakes.dart';
import 'support/pump.dart';

const _library = '../../packages/crypto/target/release/libgudvib_crypto.so';

void main() {
  testWidgets('going on air is offered to subscribers only', (tester) async {
    bool? may;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [demoModeProvider.overrideWithValue(true)],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () async => may = await mayGoLive(context, ref),
              child: const Text('direct'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('direct'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Seuls les abonnés'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(may, isFalse);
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

    test(
      'the key and title of a live reach a contact, not the server',
      () async {
        final relay = FakeRelay();
        final ann = await person(relay, 'ann');
        final ben = await person(relay, 'ben');
        final chat = await ann.open('ben');
        await ann.send(chat, 'salut');
        await ben.sync();
        relay.announced.clear();

        const first = '0b9d6a52-1111-4222-8333-944455556666';
        const second = '0b9d6a52-7777-4222-8333-944455556666';
        final key = newCallKey();
        final reached = await ann.shareLive(
          [chat, 'no such conversation'],
          id: first,
          key: key,
          video: true,
          title: 'coucher de soleil',
        );
        expect(reached, hasLength(1));
        expect(relay.everything, isNot(contains(key)));
        expect(relay.everything, isNot(contains('coucher de soleil')));
        // The server tells phones itself, once the key is there.
        expect(relay.announced, [false]);

        await ben.sync();
        final live = (await ben.lives()).single;
        expect(
          (live.id, live.key, live.video, live.title, live.author),
          (first, key, true, 'coucher de soleil', ann.userId),
        );
        // Not a message of the conversation.
        expect((await ben.conversations()).single.messages, hasLength(1));
        expect(await ann.lives(), isEmpty);

        // One per person: the next replaces it.
        await ann.shareLive([chat], id: second, key: key, video: false);
        await ben.sync();
        expect((await ben.lives()).single.id, second);
      },
    );
  });

  group('screens', () {
    Widget stage({
      bool hosting = false,
      int hearts = 0,
      List<String>? said,
      VoidCallback? onClose,
    }) => MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LiveStage(
        name: 'Jean',
        title: 'Coucher de soleil',
        avatar: const SizedBox.square(dimension: 40),
        viewers: 12,
        comments: const [LiveComment('Marie', 'Superbe')],
        hearts: hearts,
        hosting: hosting,
        onComment: said?.add,
        onHeart: () {},
        onClose: onClose ?? () {},
        onMic: () {},
        onCamera: () {},
      ),
    );

    testWidgets('a viewer comments and leaves, without the host controls', (
      tester,
    ) async {
      final said = <String>[];
      var left = false;
      await tester.pumpWidget(stage(said: said, onClose: () => left = true));
      expect(find.text('EN DIRECT'), findsOneWidget);
      expect(find.text('Jean · Coucher de soleil'), findsOneWidget);
      expect(find.textContaining('Superbe'), findsOneWidget);
      expect(find.byTooltip('Couper le micro'), findsNothing);
      await tester.enterText(find.byType(TextField), '  Bonsoir  ');
      await tester.tap(find.byTooltip('Envoyer le commentaire'));
      expect(said, ['Bonsoir']);
      await tester.tap(find.byTooltip('Quitter le direct'));
      expect(left, isTrue);
    });

    testWidgets('the host has the microphone, the camera and hearts', (
      tester,
    ) async {
      await tester.pumpWidget(stage(hosting: true, hearts: 9));
      expect(find.byTooltip('Couper le micro'), findsOneWidget);
      expect(find.byTooltip('Couper la caméra'), findsOneWidget);
      expect(find.byTooltip('Terminer le direct'), findsOneWidget);
      // Only the last hearts are drawn.
      expect(find.byIcon(Icons.favorite), findsNWidgets(7));
      await tester.pumpAndSettle();
    });

    testWidgets('the host answers a request, a viewer makes one', (
      tester,
    ) async {
      var answer = '';
      var asked = 0;
      Widget screen({required bool hosting, VoidCallback? accept}) =>
          MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LiveStage(
              name: 'Jean',
              avatar: const SizedBox.square(dimension: 40),
              viewers: 3,
              comments: const [],
              hearts: 0,
              hosting: hosting,
              onComment: (_) {},
              onHeart: () {},
              onClose: () {},
              onAsk: () => asked++,
              asks: [
                if (hosting)
                  LiveAsk(
                    name: 'marie',
                    video: true,
                    onAccept: accept,
                    onRefuse: () => answer = 'no',
                  ),
              ],
              guests: [
                if (hosting)
                  LiveGuest(name: 'paul', onRemove: () => answer = 'off'),
              ],
            ),
          );

      await tester.pumpWidget(
        screen(hosting: true, accept: () => answer = 'yes'),
      );
      expect(find.text('marie demande à rejoindre'), findsOneWidget);
      // The host does not ask to join their own broadcast.
      expect(find.byTooltip('Demander à rejoindre'), findsNothing);
      await tester.tap(find.text('Accepter'));
      expect(answer, 'yes');
      await tester.tap(find.text('Refuser'));
      expect(answer, 'no');
      await tester.tap(find.byTooltip('Retirer paul du direct'));
      expect(answer, 'off');

      // A full stage takes no one else.
      await tester.pumpWidget(screen(hosting: true));
      expect(find.text('Scène complète'), findsOneWidget);

      await tester.pumpWidget(screen(hosting: false));
      await tester.tap(find.byTooltip('Demander à rejoindre'));
      expect(asked, 1);
    });

    testWidgets('the demo goes live and leaves from the status tab', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await pumpApp(tester, demo: true);
      await tester.tap(find.text('Continuer avec Google'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'alexdemo');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Continuer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statuts').last);
      await tester.pumpAndSettle();
      expect(find.text('En direct'), findsOneWidget);
      await tester.tap(find.text('Lancer un direct'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Audio'));
      await tester.tap(find.text('Démarrer le direct'));
      await tester.pumpAndSettle();
      expect(find.text('EN DIRECT'), findsOneWidget);
      // Sound only: no camera to switch.
      expect(find.byTooltip('Couper la caméra'), findsNothing);
      expect(find.text('Marie Dérilus demande à parler'), findsOneWidget);
      await tester.tap(find.text('Accepter'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Retirer Marie Dérilus du direct'), findsOneWidget);
      await tester.tap(find.byTooltip('Terminer le direct'));
      await tester.pumpAndSettle();
      expect(find.text('Lancer un direct'), findsOneWidget);
    });
  });
}
