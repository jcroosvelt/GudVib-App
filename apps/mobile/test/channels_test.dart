import 'package:gudvib/features/groups/presentation/groups_screen.dart';

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/network/api_client.dart';
import 'package:gudvib/features/auth/auth_controller.dart';
import 'package:gudvib/features/auth/data/remote_auth_repository.dart';
import 'package:gudvib/features/channels/channels_screens.dart';
import 'package:gudvib/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('a subscriber reads, reacts and may not publish', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final asked = <String>[];
    final post = {
      'id': 'p1',
      'text': 'Bonjour à tous',
      'author': null,
      'publishAt': '2026-12-29T10:00:00Z',
      'scheduled': false,
      'edited': false,
      'pinned': false,
      'views': 12,
      'comments': 2,
      'commentsEnabled': true,
      'reactions': [
        {'emoji': '👍', 'count': 3},
      ],
      'myReaction': '',
    };
    final client = MockClient((request) async {
      final path = request.url.path;
      asked.add('${request.method} $path');
      Object body = {
        'id': 'c1',
        'handle': 'infos',
        'name': 'Infos',
        'description': '',
        'commentsEnabled': true,
        'reactionsEnabled': true,
        'forwardingAllowed': true,
        'subscribers': 1200,
        'role': 'subscriber',
      };
      if (path.endsWith('/auth/google')) {
        body = {
          'accessToken': 'a',
          'refreshToken': 'r',
          'deviceId': 'd',
          'hasPin': true,
        };
      } else if (path.endsWith('/posts')) {
        body = {
          'posts': [post],
          'more': false,
        };
      } else if (path.endsWith('/reaction')) {
        body = {...post, 'myReaction': '👍'};
      }
      return http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final session = RemoteAuthRepository(
      api: ApiClient(client, Uri.parse('https://api.example')),
      google: FakeGoogle(),
      store: MemoryStore(),
      platform: 'android',
    );
    await session.signInWithGoogle();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(session)],
        child: const MaterialApp(
          locale: Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ChannelScreen('c1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bonjour à tous'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.textContaining('non chiffré'), findsOneWidget);
    expect(find.byTooltip('Publier'), findsNothing);
    await tester.tap(find.text('👍 3'));
    await tester.pumpAndSettle();
    expect(asked, contains('PUT /v1/channels/c1/posts/p1/reaction'));
  });

  for (final (name, screen) in [
    ('the search', () => const DiscoverScreen()),
    ('the info page', () => const ChannelInfoScreen('c1')),
    ('the info page of a follower', () => const ChannelInfoScreen('c1')),
  ]) {
    testWidgets('$name opens without failing', (tester) async {
      final client = MockClient((request) async {
        final path = request.url.path;
        final body = path.endsWith('/auth/google')
            ? {'accessToken': 'a', 'refreshToken': 'r', 'deviceId': 'd'}
            : path.endsWith('/admins')
            ? {
                'admins': [
                  {
                    'displayName': 'Nadia',
                    'username': 'nadia',
                    'role': 'owner',
                  },
                ],
              }
            : path.endsWith('/discover')
            ? {'channels': <Object>[]}
            : {
                'id': 'c1',
                'name': 'Infos',
                'role': name.endsWith('follower') ? 'subscriber' : 'admin',
              };
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final session = RemoteAuthRepository(
        api: ApiClient(client, Uri.parse('https://api.example')),
        google: FakeGoogle(),
        store: MemoryStore(),
        platform: 'android',
      );
      await session.signInWithGoogle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(session)],
          child: MaterialApp(
            locale: const Locale('fr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: screen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (name == 'the info page') {
        expect(find.text('@nadia'), findsOneWidget);
        expect(find.byTooltip('Renommer le canal'), findsOneWidget);
        expect(find.byTooltip('Photo du canal'), findsOneWidget);
        expect(find.text('Ajouter une description'), findsOneWidget);
      } else if (name.endsWith('follower')) {
        // Only those who run it change it.
        expect(find.byTooltip('Renommer le canal'), findsNothing);
        expect(find.byTooltip('Photo du canal'), findsNothing);
        expect(find.text('Ajouter une description'), findsNothing);
      }
    });
  }

  testWidgets('groups and channels share one list, told apart by an icon', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((request) async {
      final body = request.url.path.endsWith('/auth/google')
          ? {'accessToken': 'a', 'refreshToken': 'r', 'deviceId': 'd'}
          : {
              'channels': [
                {
                  'id': 'c1',
                  'kind': 'channel',
                  'name': 'Radio Kiskeya',
                  'role': 'subscriber',
                  'lastText': 'Les nouvelles',
                  'lastAt': '2026-12-29T10:00:00Z',
                },
                {
                  'id': 'g1',
                  'kind': 'group',
                  'name': 'Quartier',
                  'role': 'owner',
                  'lastText': 'Réunion samedi',
                  'lastAt': '2026-12-29T11:00:00Z',
                },
              ],
            };
      return http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final session = RemoteAuthRepository(
      api: ApiClient(client, Uri.parse('https://api.example')),
      google: FakeGoogle(),
      store: MemoryStore(),
      platform: 'android',
    );
    await session.signInWithGoogle();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(session)],
        child: const MaterialApp(
          locale: Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(body: GroupsScreen()),
        ),
      ),
    );
    // Without this device's encryption, private groups cannot be listed here:
    // the loading of conversations may still be turning.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(SegmentedButton<int>), findsNothing);
    expect(find.text('Découvrir'), findsOneWidget);
    expect(find.text('Radio Kiskeya'), findsOneWidget);
    expect(find.text('Quartier'), findsOneWidget);
    expect(find.byIcon(Icons.campaign_outlined), findsOneWidget);
    expect(find.byIcon(Icons.group_outlined), findsOneWidget);
    // The latest news first.
    expect(
      tester.getTopLeft(find.text('Quartier')).dy,
      lessThan(tester.getTopLeft(find.text('Radio Kiskeya')).dy),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('anyone joins a public group at once, then writes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var joined = false;
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/subscription')) joined = true;
      final body = path.endsWith('/auth/google')
          ? {'accessToken': 'a', 'refreshToken': 'r', 'deviceId': 'd'}
          : path.endsWith('/posts')
          ? {
              'posts': [
                {
                  'id': 'p1',
                  'text': 'Réunion samedi',
                  'author': 'Nadia Dorvil',
                  'authorUsername': 'nadia',
                  'publishAt': '2026-12-29T10:00:00Z',
                  'reactions': <Object>[],
                },
              ],
              'more': false,
            }
          : {
              'id': 'g1',
              'kind': 'group',
              'handle': 'quartier',
              'name': 'Quartier',
              'subscribers': joined ? 42 : 41,
              'role': joined ? 'subscriber' : null,
            };
      return http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final session = RemoteAuthRepository(
      api: ApiClient(client, Uri.parse('https://api.example')),
      google: FakeGoogle(),
      store: MemoryStore(),
      platform: 'android',
    );
    await session.signInWithGoogle();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(session)],
        child: const MaterialApp(
          locale: Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ChannelScreen('g1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Envoyer'), findsNothing);
    await tester.tap(find.text('Rejoindre'));
    await tester.pumpAndSettle();
    // The microphone until something is written; a file can be attached.
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(find.byIcon(Icons.add_photo_alternate_outlined), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Bonjour');
    await tester.pump();
    expect(find.byTooltip('Envoyer'), findsOneWidget);
    expect(find.text('42 membres'), findsOneWidget);
    // Members are named; publishing options belong to channels only.
    expect(find.textContaining('Nadia Dorvil'), findsOneWidget);
    expect(find.text('Signer'), findsNothing);
    // Ends the refresh timer with the screen.
    await tester.pumpWidget(const SizedBox());
  });
}
