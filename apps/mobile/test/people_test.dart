import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gudvib/app/router.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/account/account_repository.dart';
import 'package:gudvib/features/account/avatars.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/chats/chats_controller.dart';
import 'package:gudvib/features/chats/data/chat_models.dart';
import 'package:gudvib/features/people/data/device_people.dart';
import 'package:gudvib/features/people/data/finders_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';
import 'support/pump.dart';

class _Phone implements DevicePeople {
  var asked = 0;

  @override
  Future<List<String>?> phonebook({bool ask = true}) async {
    if (ask) asked++;
    return ['+50937000000'];
  }

  @override
  Future<Fix> position({required bool precise, bool ask = true}) async =>
      const Found(Place(18.2341, -72.5353));
}

class _Finders implements FindersRepository {
  List<String>? book;
  Place? seen;

  @override
  Future<void> savePhonebook(List<String> numbers) async => book = numbers;

  @override
  Future<void> forgetPhonebook() async => book = null;

  @override
  Future<Suggestions> suggestions() async => Suggestions(
    enabled: book != null,
    hasNumber: true,
    items: [if (book != null) const Contact('nadia', 'Nadia Paul')],
  );

  @override
  Future<List<Nearby>> nearby(Place place) async {
    seen = place;
    return const [Nearby('marc', 'Marc Henry', 1, 'none')];
  }

  @override
  Future<void> leaveNearby() async => seen = null;
}

class _Account extends DemoAccountRepository {
  final asked = <String>[];

  @override
  Future<void> addContact(String username) async => asked.add(username);

  @override
  Future<List<Contact>> contacts() async => const [];
}

class _Chats extends ChatsController {
  final chat = Conversation(
    id: 'c1',
    username: 'sarah',
    displayName: 'Sarah Louis',
    messages: [
      ChatMessage(
        id: 'm1',
        text: 'Ok',
        sentAt: DateTime(2026, 12, 29, 22),
        mine: true,
        status: ChatMessage.read,
      ),
    ],
  );
  Place? sent;

  @override
  ChatsState build() => ChatsState(loading: false, conversations: [chat]);

  @override
  Future<void> sendPlace(String chatId, Place place, {String? replyTo}) async =>
      sent = place;
}

void main() {
  testWidgets('the phone book is only read once allowed', (tester) async {
    final phone = _Phone();
    final finders = _Finders();
    final account = _Account();
    await pumpApp(
      tester,
      overrides: [
        devicePeopleProvider.overrideWithValue(phone),
        findersProvider.overrideWithValue(finders),
        accountRepositoryProvider.overrideWithValue(account),
      ],
    );
    GoRouter.of(tester.element(find.text('Discussions').first))
        .push(Routes.contacts);
    await tester.pumpAndSettle();
    expect(finders.book, isNull);
    expect(phone.asked, 0);

    await tester.ensureVisible(find.text('Utiliser mon répertoire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Utiliser mon répertoire'));
    await tester.pumpAndSettle();
    expect(finders.book, ['+50937000000']);
    expect(find.text('Nadia Paul'), findsOneWidget);
    await tester.ensureVisible(find.text('Se connecter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(account.asked, ['nadia']);
    expect(find.text('Demande envoyée'), findsOneWidget);
  });

  testWidgets('people nearby are only looked for on a touch', (tester) async {
    final finders = _Finders();
    await pumpApp(
      tester,
      overrides: [
        devicePeopleProvider.overrideWithValue(_Phone()),
        findersProvider.overrideWithValue(finders),
        accountRepositoryProvider.overrideWithValue(_Account()),
      ],
    );
    GoRouter.of(tester.element(find.text('Discussions').first))
        .push(Routes.contacts);
    await tester.pumpAndSettle();
    await tester.tap(find.text('À proximité'));
    await tester.pumpAndSettle();
    expect(finders.seen, isNull);

    await tester.tap(find.text('Chercher autour de moi'));
    await tester.pumpAndSettle();
    expect(find.text('Marc Henry'), findsOneWidget);
    expect(find.textContaining('à moins de 1 km'), findsOneWidget);
    await tester.tap(find.text('Ne plus être visible'));
    await tester.pumpAndSettle();
    expect(finders.seen, isNull);
    expect(find.text('Marc Henry'), findsNothing);
  });

  testWidgets('my read message is ticked in the list', (tester) async {
    await pumpApp(tester, overrides: [chatsProvider.overrideWith(_Chats.new)]);
    expect(find.bySemanticsLabel(RegExp('Lu')), findsWidgets);
    expect(find.byIcon(Icons.done_all), findsOneWidget);
  });

  testWidgets('a position leaves only once confirmed', (tester) async {
    final chats = _Chats();
    final asked = <Uri>[];
    final tile = img.encodePng(img.Image(width: 256, height: 256));
    await pumpApp(
      tester,
      client: MockClient((request) async {
        asked.add(request.url);
        return http.Response.bytes(tile, 200);
      }),
      overrides: [
        chatsProvider.overrideWith(() => chats),
        devicePeopleProvider.overrideWithValue(_Phone()),
      ],
    );
    GoRouter.of(tester.element(find.text('Sarah Louis')))
        .push(Routes.chat('c1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_photo_alternate_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Position'));
    await tester.pumpAndSettle();
    expect(chats.sent, isNull);
    await tester.tap(find.text('Envoyer ma position'));
    await tester.pumpAndSettle();
    expect(chats.sent!.latitude, 18.2341);
    // With its picture of the map, so that the other side asks nothing.
    expect(chats.sent!.picture, isNotEmpty);
    expect(asked, isNotEmpty);
    expect(asked.every((uri) => uri.host == 'tile.openstreetmap.org'), isTrue);
  });

  test('a photo already seen stays when the server refuses', () async {
    var refuse = false;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/avatar')) {
        return refuse
            ? http.Response('{}', 429)
            : http.Response(jsonEncode({'image': 'AQID'}), 200);
      }
      return http.Response(
        jsonEncode({
          'accessToken': 'a',
          'refreshToken': 'r',
          'expiresIn': 900,
          'deviceId': 'd',
          'deviceSecret': 's',
          'profile': {'username': 'moi', 'displayName': 'Moi'},
        }),
        200,
      );
    });
    final session = RemoteAuthRepository(
      api: ApiClient(client, Uri.parse('https://api.example')),
      google: FakeGoogle(),
      store: MemoryStore(),
      platform: 'android',
      cache: MemoryBlobs(),
    );
    await session.signInWithGoogle();

    Future<Uint8List?> photo() async {
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(session)],
      );
      addTearDown(container.dispose);
      container.listen(avatarProvider('sarah'), (_, _) {});
      return container.read(avatarProvider('sarah').future);
    }

    expect(await photo(), [1, 2, 3]);
    // As after the application is opened again, with the server refusing.
    refuse = true;
    expect(await photo(), [1, 2, 3]);
  });
}
